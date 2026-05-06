import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/websocket_service.dart';
import '../../core/providers/connection_provider.dart';
import '../../utils/oem/oem_compat_manager.dart';

class KeepaliveManager {
  static const _controlChannel = MethodChannel('syncbridge/keepalive_control');
  static const _eventChannel = EventChannel('syncbridge/native_events');

  final WebSocketService _wsService;
  final OemCompatManager _oemManager;

  KeepaliveManager(this._wsService, this._oemManager) {
    _init();
  }

  void _init() {
    if (!Platform.isAndroid) return;

    _eventChannel.receiveBroadcastStream().listen((dynamic event) {
      if (event is Map) {
        final String? type = event['event'];
        if (type == 'triggerReconnect') {
          _wsService.reconnect();
        } else if (type == 'heartbeat_ping') {
          // Native service wants us to send a heartbeat over WS
          _sendWsHeartbeat();
        }
      }
    });

    start();
  }

  void _sendWsHeartbeat() {
    // Implement actual heartbeat message sending if desired, 
    // or just rely on the reconnect logic to keep socket alive.
  }

  Future<void> start() async {
    if (!Platform.isAndroid) return;

    final config = _oemManager.getKeepaliveConfig();
    try {
      await _controlChannel.invokeMethod('startKeepalive', {
        'intervalMs': config.heartbeatIntervalMs,
      });
    } catch (e) {
      // Ignore
    }
  }

  Future<void> stop() async {
    if (!Platform.isAndroid) return;
    try {
      await _controlChannel.invokeMethod('stopKeepalive');
    } catch (e) {
      // Ignore
    }
  }

  /// Called when we receive a heartbeat from the peer to tell the native service
  /// that the connection is still healthy.
  void notifyHeartbeatReceived() {
    // This could be used to reset native timers if needed
  }
}

final keepaliveManagerProvider = Provider<KeepaliveManager>((ref) {
  final ws = ref.watch(websocketServiceProvider);
  final oem = ref.watch(oemCompatManagerProvider).maybeWhen(
    data: (mgr) => mgr,
    orElse: () => null,
  );

  if (oem == null) {
    // Wait for OEM manager to be ready
    return KeepaliveManager(ws, OemCompatManager.stockConfig());
  }

  return KeepaliveManager(ws, oem);
});
