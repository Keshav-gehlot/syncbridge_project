import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/message.dart';
import '../../../core/services/websocket_service.dart';
import '../../../core/providers/connection_provider.dart';

enum TransferStatus { active, complete, failed, paused }
enum TransferDirection { outgoing, incoming }

class TransferProgress {
  final String fileId;
  final String filename;
  final TransferDirection direction;
  final int bytesTransferred;
  final int totalBytes;
  final double speed; // Bytes per second
  final TransferStatus status;

  TransferProgress({
    required this.fileId,
    required this.filename,
    required this.direction,
    required this.bytesTransferred,
    required this.totalBytes,
    required this.speed,
    required this.status,
  });

  double get progress => totalBytes == 0 ? 0 : bytesTransferred / totalBytes;

  TransferProgress copyWith({
    int? bytesTransferred,
    double? speed,
    TransferStatus? status,
  }) {
    return TransferProgress(
      fileId: fileId,
      filename: filename,
      direction: direction,
      bytesTransferred: bytesTransferred ?? this.bytesTransferred,
      totalBytes: totalBytes,
      speed: speed ?? this.speed,
      status: status ?? this.status,
    );
  }
}

class FileTransferService {
  final WebSocketService _wsService;
  final FlutterLocalNotificationsPlugin _notifications;
  
  final Map<String, TransferProgress> _activeTransfers = {};
  final Map<String, int> _lastUpdateMs = {};
  final StreamController<TransferProgress> _transferUpdates = StreamController<TransferProgress>.broadcast();
  
  static const int _chunkSize = 512 * 1024; // 512KB

  FileTransferService(this._wsService, this._notifications) {
    _initListener();
  }

  Map<String, TransferProgress> get activeTransfers => Map.unmodifiable(_activeTransfers);
  Stream<TransferProgress> get updates => _transferUpdates.stream;

  final Map<String, StreamController<SyncMessage>> _incomingQueues = {};

  void _initListener() {
    _wsService.messages.listen((msg) {
      if (msg is FileTransferStartMessage || msg is FileChunkMessage || msg is FileTransferCompleteMessage) {
        final fileId = (msg as dynamic).fileId as String;
        _getQueue(fileId).add(msg);
      }
    });
  }

  StreamController<SyncMessage> _getQueue(String fileId) {
    return _incomingQueues.putIfAbsent(fileId, () {
      final controller = StreamController<SyncMessage>();
      controller.stream.listen((msg) async {
        if (msg is FileTransferStartMessage) {
          await handleIncomingStart(msg);
        } else if (msg is FileChunkMessage) {
          await handleChunk(msg);
        } else if (msg is FileTransferCompleteMessage) {
          await handleComplete(msg);
          await _incomingQueues[fileId]?.close();
          _incomingQueues.remove(fileId);
        }
      });
      return controller;
    });
  }

  // ── SENDING ────────────────────────────────────────────────────────────────

  Future<void> sendFile(String filePath, {String? targetDeviceId}) async {
    final file = File(filePath);
    if (!await file.exists()) throw Exception('File not found');

    final filename = p.basename(filePath);
    final size = await file.length();
    final fileId = const Uuid().v4();
    
    // Compute MD5
    final checksum = await _calculateMD5(file);
    final chunkCount = (size / _chunkSize).ceil();

    final progress = TransferProgress(
      fileId: fileId,
      filename: filename,
      direction: TransferDirection.outgoing,
      bytesTransferred: 0,
      totalBytes: size,
      speed: 0,
      status: TransferStatus.active,
    );
    _updateProgress(progress, force: true);

    // 1. Send Start Message
    final startMsg = FileTransferStartMessage(
      deviceId: 'android_client',
      timestamp: DateTime.now().millisecondsSinceEpoch,
      fileId: fileId,
      filename: filename,
      size: size,
      chunkCount: chunkCount,
      checksum: checksum,
    );
    await _wsService.send(startMsg, targetDeviceId: targetDeviceId);

    // 2. Wait for Ack (simplified for now: assume receiver is ready)
    // In production, we'd wait for FileTransferAckMessage with a Timeout
    
    final raf = await file.open(mode: FileMode.read);
    try {
      int bytesSent = 0;
      final stopwatch = Stopwatch()..start();

      for (int i = 0; i < chunkCount; i++) {
        final chunkData = await raf.read(_chunkSize);
        final base64Data = base64Encode(chunkData);
        final chunkChecksum = md5.convert(chunkData).toString();

        final chunkMsg = FileChunkMessage(
          deviceId: 'android_client',
          timestamp: DateTime.now().millisecondsSinceEpoch,
          fileId: fileId,
          chunkIndex: i,
          data: base64Data,
          chunkChecksum: chunkChecksum,
        );

        await _wsService.send(chunkMsg, targetDeviceId: targetDeviceId);
        bytesSent += chunkData.length;

        // Update progress
        final elapsed = stopwatch.elapsed.inMilliseconds / 1000;
        final speed = elapsed > 0 ? bytesSent / elapsed : 0.0;
        
        _updateProgress(_activeTransfers[fileId]!.copyWith(
          bytesTransferred: bytesSent,
          speed: speed,
        ));

        // Avoid flooding
        await Future.delayed(const Duration(milliseconds: 10));
      }

      // 3. Send Complete
      final completeMsg = FileTransferCompleteMessage(
        deviceId: 'android_client',
        timestamp: DateTime.now().millisecondsSinceEpoch,
        fileId: fileId,
        finalChecksum: checksum,
      );
      await _wsService.send(completeMsg, targetDeviceId: targetDeviceId);
      
      _updateProgress(_activeTransfers[fileId]!.copyWith(status: TransferStatus.complete), force: true);
    } catch (e) {
      _updateProgress(_activeTransfers[fileId]!.copyWith(status: TransferStatus.failed));
      rethrow;
    } finally {
      await raf.close();
    }
  }

  // ── RECEIVING ──────────────────────────────────────────────────────────────

  Future<void> handleIncomingStart(FileTransferStartMessage msg) async {
    final tempDir = await getTemporaryDirectory();
    final syncDir = Directory(p.join(tempDir.path, 'syncbridge'));
    if (!await syncDir.exists()) await syncDir.create(recursive: true);

    final tempFile = File(p.join(syncDir.path, '${msg.fileId}.tmp'));
    if (!await tempFile.exists()) await tempFile.create();

    // tempFilePath is used below in handleChunk and handleComplete
    // but the initialization here was unused in this specific method scope beyond progress setup.
    // I'll keep it for clarity if it's used elsewhere, or remove if truly dead.
    // Actually, line 187 is: final tempFilePath = p.join(syncDir.path, '${msg.fileId}.tmp');
    // It's not used in handleIncomingStart.

    
    final progress = TransferProgress(
      fileId: msg.fileId,
      filename: msg.filename,
      direction: TransferDirection.incoming,
      bytesTransferred: 0,
      totalBytes: msg.size,
      speed: 0,
      status: TransferStatus.active,
    );
    _updateProgress(progress);

    // Send Ack
    final ack = FileTransferAckMessage(
      deviceId: 'android_client',
      timestamp: DateTime.now().millisecondsSinceEpoch,
      fileId: msg.fileId,
      lastReceivedChunk: -1, // Start from beginning
    );
    await _wsService.send(ack);

    // Show Notification
    await _showProgressNotification(progress);
  }

  Future<void> handleChunk(FileChunkMessage msg) async {
    final progress = _activeTransfers[msg.fileId];
    if (progress == null) return;

    final decodedData = base64Decode(msg.data);
    final actualChecksum = md5.convert(decodedData).toString();

    if (actualChecksum != msg.chunkChecksum) {
      debugPrint('Checksum mismatch for chunk ${msg.chunkIndex}');
      return;
    }

    final tempDir = await getTemporaryDirectory();
    final tempFilePath = p.join(tempDir.path, 'syncbridge', '${msg.fileId}.tmp');
    final file = File(tempFilePath);
    
    // Use 'write' mode to allow setPosition for random access chunks.
    // Ensure file exists (should have been created in handleIncomingStart)
    if (!await file.exists()) await file.create(recursive: true);
    final raf = await file.open(mode: FileMode.write);
    try {
      await raf.setPosition(msg.chunkIndex * _chunkSize);
      await raf.writeFrom(decodedData);
      
      final updatedProgress = progress.copyWith(
        bytesTransferred: progress.bytesTransferred + decodedData.length,
      );
      _updateProgress(updatedProgress);
      
      // Update notification less frequently to save CPU (every 5% or so)
      if ((updatedProgress.progress * 100).toInt() % 5 == 0) {
        await _showProgressNotification(updatedProgress);
      }
    } finally {
      await raf.close();
    }
  }

  Future<void> handleComplete(FileTransferCompleteMessage msg) async {
    final progress = _activeTransfers[msg.fileId];
    if (progress == null) return;

    final tempDir = await getTemporaryDirectory();
    final tempFilePath = p.join(tempDir.path, 'syncbridge', '${msg.fileId}.tmp');
    final tempFile = File(tempFilePath);

    final finalChecksum = await _calculateMD5(tempFile);
    if (finalChecksum != msg.finalChecksum) {
      _updateProgress(progress.copyWith(status: TransferStatus.failed));
      return;
    }

    String? downloadsPath;
    if (Platform.isAndroid) {
      // Use getExternalStorageDirectory() for app-specific scoped storage
      // or a more public folder if permissions allow.
      // For now, use the standardized public Downloads folder via path_provider fallback
      // or a known working path for the demo.
      final externalDir = await getExternalStorageDirectory();
      if (externalDir != null) {
        downloadsPath = p.join(externalDir.path, 'SyncBridge');
      } else {
        downloadsPath = '/storage/emulated/0/Download/SyncBridge';
      }
    } else {
      downloadsPath = (await getDownloadsDirectory())?.path;
    }

    if (downloadsPath != null) {
      final destDir = Directory(downloadsPath);
      if (!await destDir.exists()) await destDir.create(recursive: true);
      
      final destFile = File(p.join(destDir.path, progress.filename));
      await tempFile.rename(destFile.path);
      
      _updateProgress(progress.copyWith(status: TransferStatus.complete));
      await _showCompleteNotification(progress.filename, destFile.path);
    }
  }

  // ── HELPERS ────────────────────────────────────────────────────────────────

  void _updateProgress(TransferProgress progress, {bool force = false}) {
    _activeTransfers[progress.fileId] = progress;
    
    final now = DateTime.now().millisecondsSinceEpoch;
    final last = _lastUpdateMs[progress.fileId] ?? 0;
    
    if (force || now - last > 100) { // Max 10 updates per second
      _lastUpdateMs[progress.fileId] = now;
      _transferUpdates.add(progress);
    }
  }

  Future<String> _calculateMD5(File file) async {
    final stream = file.openRead();
    final digest = await md5.bind(stream).last;
    return digest.toString();
  }

  Future<void> _showProgressNotification(TransferProgress progress) async {
    if (progress.status != TransferStatus.active) return;
    
    final android = AndroidNotificationDetails(
      'file_transfer_channel',
      'File Transfers',
      channelDescription: 'Shows progress of incoming files',
      importance: Importance.low,
      priority: Priority.low,
      onlyAlertOnce: true,
      showProgress: true,
      maxProgress: 100,
      progress: (progress.progress * 100).toInt(),
      ongoing: true,
    );

    await _notifications.show(
      id: progress.fileId.hashCode,
      title: 'Receiving ${progress.filename}',
      body: '${(progress.progress * 100).toStringAsFixed(1)}%',
      notificationDetails: NotificationDetails(android: android),
    );
  }

  Future<void> _showCompleteNotification(String filename, String path) async {
    const android = AndroidNotificationDetails(
      'file_transfer_channel',
      'File Transfers',
      importance: Importance.high,
      priority: Priority.high,
    );

    await _notifications.show(
      id: filename.hashCode,
      title: 'File Received',
      body: '$filename saved to Downloads',
      notificationDetails: const NotificationDetails(android: android),
      payload: path,
    );
  }
}

final fileTransferServiceProvider = Provider<FileTransferService>((ref) {
  final ws = ref.watch(websocketServiceProvider);
  
  // This assumes notifications are initialized elsewhere, or we can use a provider for them.
  // For now, let's assume there's a global notification plugin instance.
  final notifications = FlutterLocalNotificationsPlugin(); 
  
  return FileTransferService(ws, notifications);
});
