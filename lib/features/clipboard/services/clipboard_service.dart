import 'dart:async';
import 'dart:collection';
import 'dart:math';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/message.dart';
import '../../../core/constants/keys.dart';
import '../../../core/providers/connection_provider.dart';
import '../../../core/services/websocket_service.dart';
import '../models/clipboard_event.dart';

class _TagEntry {
  const _TagEntry(this.tag, this.timestamp);
  final String tag;
  final int timestamp;
}

class ClipboardService with WidgetsBindingObserver {
  static const _events = EventChannel('syncbridge/clipboard_events');

  final WebSocketService _wsService;
  final _recentOutgoingTags = Queue<_TagEntry>();
  String? _lastReceivedContent;
  String? _lastSentContent;
  StreamSubscription? _localSubscription;
  StreamSubscription? _wsSubscription;
  
  final _localChangesController = StreamController<ClipboardEvent>.broadcast();
  Stream<ClipboardEvent> get localChanges => _localChangesController.stream;

  ClipboardService(this._wsService) {
    WidgetsBinding.instance.addObserver(this);
    _initLocalListener();
    _initWsListener();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkAndSyncCurrentClipboard();
    }
  }

  void _initLocalListener() {
    if (Platform.isAndroid) {
      _localSubscription = _events.receiveBroadcastStream().listen((dynamic event) {
        if (event is Map) {
          final Map<String, dynamic> json = Map<String, dynamic>.from(event);
          final clipboardEvent = ClipboardEvent.fromJson(json);
          handleLocalChange(clipboardEvent);
        }
      });
    } else {
      // Desktop: Poll clipboard every 2 seconds
      Timer.periodic(const Duration(seconds: 2), (_) {
        _checkAndSyncCurrentClipboard();
      });
    }
  }

  Future<void> _checkAndSyncCurrentClipboard() async {
    final text = await getLocalClipboard();
    if (text != null && text.isNotEmpty) {
      if (text != _lastReceivedContent && text != _lastSentContent) {
        final clipboardEvent = ClipboardEvent(
          content: text,
          format: "text/plain",
          timestamp: DateTime.now().millisecondsSinceEpoch,
          sourceTag: "manual_poll",
          direction: "local",
        );
        handleLocalChange(clipboardEvent);
      }
    }
  }

  void _initWsListener() {
    _wsSubscription = _wsService.messages.listen((msg) {
      if (msg is ClipboardSyncMessage) {
        handleIncoming(msg);
      }
    });
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _localSubscription?.cancel();
    _wsSubscription?.cancel();
    _localChangesController.close();
  }

  Future<String?> getLocalClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      return data?.text;
    } catch (e) {
      // Ignore
    }
    return null;
  }

  Future<void> setLocalClipboard(String content) async {
    try {
      await Clipboard.setData(ClipboardData(text: content));
    } catch (e) {
      // Ignore
    }
  }

  void handleIncoming(ClipboardSyncMessage msg) {
    final now = DateTime.now().millisecondsSinceEpoch;
    
    // Evict old entries > 10s
    while (_recentOutgoingTags.isNotEmpty && (now - _recentOutgoingTags.first.timestamp > 10000)) {
      _recentOutgoingTags.removeFirst();
    }

    // Check if match
    if (_recentOutgoingTags.any((e) => e.tag == msg.sourceTag)) {
      return; // Silent drop
    }

    // Mark and set logic
    final localCopyTag = "remote_received_${msg.sourceTag}";
    _recentOutgoingTags.addLast(_TagEntry(localCopyTag, now));
    while (_recentOutgoingTags.length > 15) {
      _recentOutgoingTags.removeFirst();
    }

    _lastReceivedContent = msg.content;
    setLocalClipboard(msg.content);
    
    // Show SnackBar if app is in foreground
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      rootScaffoldMessengerKey.currentState?.showSnackBar(
        const SnackBar(content: Text('Clipboard updated from Desktop')),
      );
    }
    
    // Fire to local stream so UI updates history
    _localChangesController.add(ClipboardEvent(
      content: msg.content,
      format: msg.format,
      timestamp: now,
      sourceTag: msg.sourceTag,
      direction: 'desktop_to_android',
    ));
  }

  void handleLocalChange(ClipboardEvent event) {
    if (event.sourceTag.startsWith("remote_received")) return;
    
    // Prevent echo loop if this change was just received from desktop
    if (event.content == _lastReceivedContent) return;
    
    _lastSentContent = event.content;
    final now = DateTime.now().millisecondsSinceEpoch;
    
    // Generate unique ID
    final newTag = "tag_${now}_${Random().nextInt(999999)}";
    
    _recentOutgoingTags.addLast(_TagEntry(newTag, now));
    while (_recentOutgoingTags.length > 15) {
      _recentOutgoingTags.removeFirst();
    }
    
    // Build Sync message
    final msg = ClipboardSyncMessage(
      deviceId: "android_client", 
      timestamp: now,
      content: event.content,
      format: event.format,
      sourceTag: newTag,
      direction: "android_to_desktop",
    );
    
    _wsService.send(msg);
    
    // Add to history stream
    _localChangesController.add(ClipboardEvent(
      content: event.content,
      format: event.format,
      timestamp: now,
      sourceTag: newTag,
      direction: 'android_to_desktop',
    ));
  }
}

final clipboardServiceProvider = Provider<ClipboardService>((ref) {
  final wsService = ref.watch(websocketServiceProvider);
  final service = ClipboardService(wsService);
  ref.onDispose(() => service.dispose());
  return service;
});
