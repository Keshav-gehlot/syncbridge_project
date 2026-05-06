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
        final String? type = event['event'] as String?;
        if (type == 'triggerReconnect') {
          _wsService.reconnect();
        } else if (type == 'heartbeat_ping') {
          _sendWsHeartbeat();
        }
      }
    });

    start();
  }

  void _sendWsHeartbeat() {
    // Heartbeat is handled by the WebSocketService's own timer;
    // this hook exists for native-initiated pings.
  }

  Future<void> start() async {
    if (!Platform.isAndroid) return;

    final config = _oemManager.getKeepaliveConfig();
    try {
      await _controlChannel.invokeMethod('startKeepalive', {
        'intervalMs': config.heartbeatIntervalMs,
      });
    } catch (_) {}
  }

  Future<void> stop() async {
    if (!Platform.isAndroid) return;
    try {
      await _controlChannel.invokeMethod('stopKeepalive');
    } catch (_) {}
  }

  void notifyHeartbeatReceived() {}
}

final keepaliveManagerProvider = Provider<KeepaliveManager>((ref) {
  final ws = ref.watch(websocketServiceProvider);
  final oemAsync = ref.watch(oemCompatManagerProvider);

  final oem = oemAsync.maybeWhen(
    data: (mgr) => mgr,
    orElse: () => null,
  );

  if (oem == null) {
    return KeepaliveManager(ws, OemCompatManager.instance);
  }

  return KeepaliveManager(ws, oem);
});
