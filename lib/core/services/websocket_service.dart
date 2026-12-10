import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';

import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../models/message.dart';
import 'crypto_service.dart';

enum ConnectionState {
  disconnected,
  connecting,
  connected,
  reconnecting,
}

class WebSocketService {
  WebSocketService(
    this._cryptoService, {
    Uint8List? encryptionKey,
  }) : _encryptionKey = encryptionKey;

  final CryptoService _cryptoService;

  final StreamController<SyncMessage> _messagesController =
      StreamController<SyncMessage>.broadcast();
  final StreamController<ConnectionState> _connectionStateController =
      StreamController<ConnectionState>.broadcast();

  final Map<String, WebSocketChannel> _channels = {};
  final Map<String, StreamSubscription<dynamic>> _socketSubscriptions = {};
  final Map<String, Timer> _heartbeatTimers = {};
  final Map<String, Timer> _heartbeatTimeoutTimers = {};
  
  Timer? _reconnectTimer;

  String? _host;
  int? _port;
  String? _pendingDeviceId;
  Uint8List? _encryptionKey;
  
  final Map<String, ConnectionState> _deviceStates = {};
  int _reconnectAttempt = 0;
  bool _manualDisconnect = false;

  Stream<SyncMessage> get messages => _messagesController.stream;

  Stream<ConnectionState> get connectionState => _connectionStateController.stream;

  bool get isConnected => _deviceStates.values.any((s) => s == ConnectionState.connected);

  List<String> get connectedDeviceIds => _deviceStates.entries
      .where((e) => e.value == ConnectionState.connected)
      .map((e) => e.key)
      .toList();

  Map<String, ConnectionState> get deviceStates => Map.unmodifiable(_deviceStates);

  void setEncryptionKey(Uint8List key) {
    _encryptionKey = key;
  }

  void clearEncryptionKey() {
    _encryptionKey = null;
  }

  Future<void> reconnect() async {
    final host = _host;
    final port = _port;
    final deviceId = _pendingDeviceId;
    if (host != null && port != null && deviceId != null) {
      await connect(host, port, deviceId);
    }
  }

  Future<void> connect(String host, int port, String deviceId) async {
    if (_channels.length >= 5) {
      throw StateError('Maximum connection limit (5) reached.');
    }

    _host = host;
    _port = port;
    _pendingDeviceId = deviceId;
    _manualDisconnect = false;
    _reconnectTimer?.cancel();

    _emitConnectionState(deviceId, ConnectionState.connecting);

    final uri = Uri.parse('ws://$host:$port/ws/$deviceId');

    try {
      final channel = IOWebSocketChannel.connect(uri);
      final sub = channel.stream.listen(
        (data) => _handleIncomingData(deviceId, data),
        onError: (e) => _handleSocketError(deviceId, e),
        onDone: () => _handleSocketDone(deviceId),
        cancelOnError: true,
      );

      _channels[deviceId] = channel;
      _socketSubscriptions[deviceId] = sub;
      _reconnectAttempt = 0;
      _emitConnectionState(deviceId, ConnectionState.connected);
      startSession(deviceId);
    } on Object catch (error) {
      _handleSocketError(deviceId, error);
      rethrow;
    }
  }

  void acceptConnection(WebSocketChannel channel, String deviceId) {
    if (_channels.length >= 5) {
      channel.sink.close(1008, 'Max connections reached');
      return;
    }

    _manualDisconnect = false;
    _reconnectTimer?.cancel();

    _emitConnectionState(deviceId, ConnectionState.connecting);

    final sub = channel.stream.listen(
      (data) => _handleIncomingData(deviceId, data),
      onError: (e) => _handleSocketError(deviceId, e),
      onDone: () => _handleSocketDone(deviceId),
      cancelOnError: true,
    );

    _channels[deviceId] = channel;
    _socketSubscriptions[deviceId] = sub;
    _reconnectAttempt = 0;
    _emitConnectionState(deviceId, ConnectionState.connected);
  }

  Future<void> disconnect([String? deviceId]) async {
    if (deviceId != null) {
      await _socketSubscriptions[deviceId]?.cancel();
      await _channels[deviceId]?.sink.close();
      _socketSubscriptions.remove(deviceId);
      _channels.remove(deviceId);
      _heartbeatTimers[deviceId]?.cancel();
      _heartbeatTimeoutTimers.remove(deviceId);
      _emitConnectionState(deviceId, ConnectionState.disconnected);
    } else {
      _manualDisconnect = true;
      _reconnectTimer?.cancel();

      for (final deviceId in _channels.keys.toList()) {
        await disconnect(deviceId);
      }
      
      _pendingDeviceId = null;
      clearEncryptionKey();
    }
  }

  Future<void> send(SyncMessage message, {String? targetDeviceId}) async {
    final Map<String, WebSocketChannel> targets = {};
    
    if (targetDeviceId != null) {
      if (_channels.containsKey(targetDeviceId)) {
        targets[targetDeviceId] = _channels[targetDeviceId]!;
      }
    } else {
      targets.addAll(_channels);
    }

    if (targets.isEmpty) {
      return; // No connected targets
    }

    final plaintext = jsonEncode(message.toJson());
    final encryptedPayload = _encryptPayload(plaintext);
    final envelope = utf8.encode(
      jsonEncode(<String, dynamic>{'payload': encryptedPayload}),
    );

    for (final channel in targets.values) {
      channel.sink.add(envelope);
    }
  }

  void startSession(String deviceId) {
    _startHeartbeat(deviceId);
  }

  void _startHeartbeat(String deviceId) {
    _heartbeatTimers[deviceId]?.cancel();
    _heartbeatTimeoutTimers[deviceId]?.cancel();

    void sendHeartbeat() {
      if (!_channels.containsKey(deviceId) || _deviceStates[deviceId] != ConnectionState.connected) {
        return;
      }

      _heartbeatTimeoutTimers[deviceId]?.cancel();
      _heartbeatTimeoutTimers[deviceId] = Timer(const Duration(seconds: 10), () {
        if (_deviceStates[deviceId] == ConnectionState.connected) {
          _handleSocketError(deviceId, const WebSocketException('Heartbeat timeout.'));
        }
      });

      unawaited(
        send(
          HeartbeatMessage(
            deviceId: 'android_client', // We should probably get our actual ID
            timestamp: DateTime.now().millisecondsSinceEpoch,
            latencyMs: 0,
          ),
          targetDeviceId: deviceId,
        ),
      );
    }

    sendHeartbeat();
    _heartbeatTimers[deviceId] = Timer.periodic(
      const Duration(seconds: 15),
      (_) => sendHeartbeat(),
    );
  }

  void _scheduleReconnect(String deviceId) {
    if (_manualDisconnect || _host == null || _port == null || deviceId != _pendingDeviceId) {
      _emitConnectionState(deviceId, ConnectionState.disconnected);
      return;
    }

    _reconnectAttempt += 1;
    final delaySeconds = switch (_reconnectAttempt) {
      1 => 2,
      2 => 4,
      3 => 8,
      4 => 16,
      5 => 32,
      _ => 60,
    };

    _emitConnectionState(deviceId, ConnectionState.reconnecting);

    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      final host = _host;
      final port = _port;
      if (host != null && port != null && !_manualDisconnect) {
        unawaited(connect(host, port, deviceId));
      }
    });
  }

  void _handleIncomingData(String deviceId, dynamic data) {
    try {
      final rawText = _decodeIncomingData(data);
      if (rawText == null) {
        return;
      }

      final envelopeDecoded = jsonDecode(rawText);
      final envelope = envelopeDecoded is Map
          ? Map<String, dynamic>.from(envelopeDecoded)
          : <String, dynamic>{};

      final payload = envelope['payload'];
      final encrypted = payload is String && _encryptionKey != null;
      final payloadJson = payload is String ? _decryptPayload(payload) : rawText;
      final decodedPayload = jsonDecode(payloadJson);
      if (decodedPayload is! Map) {
        return;
      }

      final message = SyncMessage.fromJson(Map<String, dynamic>.from(decodedPayload));
      if (!shouldDeliver(message, encrypted: encrypted)) {
        debugPrint('Dropped unencrypted ${message.runtimeType} from $deviceId (no paired session)');
        return;
      }
      if (message is HeartbeatMessage) {
        _heartbeatTimeoutTimers[deviceId]?.cancel();
      }

      if (_deviceStates[deviceId] != ConnectionState.connected) {
        _emitConnectionState(deviceId, ConnectionState.connected);
      }

      _messagesController.add(message);
    } catch (error) {
      _handleSocketError(deviceId, error);
    }
  }

  /// Security gate: anyone on the LAN can open a socket to port 8765, so only
  /// the pairing handshake, heartbeats and disconnects may arrive unencrypted.
  /// Everything else (clipboard, files, notifications, remote commands) needs
  /// the ECDH session key, i.e. a paired device.
  @visibleForTesting
  static bool shouldDeliver(SyncMessage message, {required bool encrypted}) =>
      encrypted ||
      message is PairRequestMessage ||
      message is PairConfirmMessage ||
      message is HeartbeatMessage ||
      message is DisconnectMessage;

  String? _decodeIncomingData(dynamic data) {
    if (data is String) {
      return data;
    }
    if (data is List<int>) {
      return utf8.decode(data);
    }
    return null;
  }

  String _encryptPayload(String payload) {
    final key = _encryptionKey;
    if (key == null) {
      return payload;
    }

    return _cryptoService.encryptToBase64(plaintext: payload, key: key);
  }

  String _decryptPayload(String payload) {
    final key = _encryptionKey;
    if (key == null) {
      return payload;
    }

    return _cryptoService.decryptFromBase64(encrypted: payload, key: key);
  }

  void _handleSocketError(String deviceId, Object error) {
    if (_manualDisconnect) return;
    _emitConnectionState(deviceId, ConnectionState.disconnected);
    _scheduleReconnect(deviceId);
  }

  void _handleSocketDone(String deviceId) {
    if (_manualDisconnect) return;
    _emitConnectionState(deviceId, ConnectionState.disconnected);
    _scheduleReconnect(deviceId);
  }

  void _emitConnectionState(String deviceId, ConnectionState state) {
    _deviceStates[deviceId] = state;
    _connectionStateController.add(state);
  }

  Future<void> dispose() async {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    
    for (final timer in _heartbeatTimers.values) {
      timer.cancel();
    }
    for (final timer in _heartbeatTimeoutTimers.values) {
      timer.cancel();
    }
    
    await disconnect();
    await _messagesController.close();
    await _connectionStateController.close();
  }
}
