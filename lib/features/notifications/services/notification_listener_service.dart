import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/message.dart';
import '../../../core/providers/connection_provider.dart';
import '../models/app_notification.dart';
import '../providers/notifications_provider.dart';

// ── Channel constants ──────────────────────────────────────────────────────

const _kMethodChannel = MethodChannel('syncbridge/notifications');
const _kEventChannel  = EventChannel('syncbridge/notification_events');

// ── Service ────────────────────────────────────────────────────────────────

/// Bridges the native NotificationListenerService to the Riverpod state
/// and also forwards notifications received over WebSocket.
class NotificationMirrorService {
  NotificationMirrorService(this._ref) {
    _initNativeListener();
    _initWsListener();
  }

  final Ref _ref;

  StreamSubscription? _nativeSub;
  StreamSubscription? _wsSub;

  // ── Public API ─────────────────────────────────────────────────────────

  static Future<bool> isListenerEnabled() async {
    if (!Platform.isAndroid) return true;
    try {
      return await _kMethodChannel.invokeMethod<bool>('isListenerEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> requestListenerPermission() async {
    if (!Platform.isAndroid) return;
    try {
      await _kMethodChannel.invokeMethod<void>('requestListenerPermission');
    } catch (_) {}
  }

  void dispose() {
    _nativeSub?.cancel();
    _wsSub?.cancel();
  }

  // ── Private ────────────────────────────────────────────────────────────

  void _initNativeListener() {
    if (!Platform.isAndroid) return;
    _nativeSub = _kEventChannel.receiveBroadcastStream().listen(
      (dynamic event) {
        if (event is! Map) return;
        final map = Map<String, dynamic>.from(event as Map<Object?, Object?>);
        _handleNativeEvent(map);
      },
      onError: (_) {},
    );
  }

  void _handleNativeEvent(Map<String, dynamic> map) {
    final type = map['type'] as String?;
    final notifier = _ref.read(notificationsProvider.notifier);

    if (type == 'posted') {
      final actions = (map['actions'] as List?)?.cast<String>() ?? <String>[];
      final notification = AppNotification(
        key:        map['key'] as String? ?? '',
        appName:    map['appName'] as String? ?? map['packageName'] as String? ?? '',
        title:      map['title'] as String? ?? '',
        content:    map['content'] as String? ?? '',
        receivedAt: DateTime.fromMillisecondsSinceEpoch(
                      map['postTime'] as int? ?? 0),
        actions:    actions,
      );
      notifier.add(notification);
    } else if (type == 'removed') {
      final key = map['key'] as String? ?? '';
      if (key.isNotEmpty) notifier.remove(key);
    }
  }

  void _initWsListener() {
    final ws = _ref.read(websocketServiceProvider);
    _wsSub = ws.messages.listen((msg) {
      if (msg is NotificationPushMessage) {
        final notification = AppNotification(
          key:        msg.notificationKey,
          appName:    msg.appName,
          title:      msg.title,
          content:    msg.content,
          receivedAt: DateTime.fromMillisecondsSinceEpoch(msg.timestamp),
          actions:    msg.actions,
        );
        _ref.read(notificationsProvider.notifier).add(notification);
      } else if (msg is NotificationRemovedMessage) {
        _ref.read(notificationsProvider.notifier).remove(msg.notificationKey);
      }
    });
  }
}

// ── Provider ───────────────────────────────────────────────────────────────

final notificationMirrorServiceProvider = Provider<NotificationMirrorService>((ref) {
  final service = NotificationMirrorService(ref);
  ref.onDispose(service.dispose);
  return service;
});
