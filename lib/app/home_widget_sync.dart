import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:home_widget/home_widget.dart';

import '../core/providers/connection_provider.dart';

/// Mirrors the connection state into the Android home-screen widget
/// (android/app/src/main/kotlin/com/syncbridge/SyncWidgetProvider.kt).
class HomeWidgetSync {
  static const _provider = 'com.syncbridge.SyncWidgetProvider';

  static Future<void> push(ConnectionStateModel s) async {
    if (defaultTargetPlatform != TargetPlatform.android || kIsWeb) return;
    final linked = s.devices.values.where((d) => d == AppConnectionStatus.connected).length;
    final (status, detail) = switch (s.status) {
      AppConnectionStatus.connected => (
          'Linked',
          linked == 1 ? '1 computer connected' : '$linked computers connected',
        ),
      AppConnectionStatus.connecting || AppConnectionStatus.reconnecting => (
          'Connecting…',
          'Looking for your computer on this network',
        ),
      AppConnectionStatus.disconnected => (
          'Not linked',
          s.lastError ?? 'Open SyncBridge to pair a computer',
        ),
    };
    try {
      await HomeWidget.saveWidgetData<String>('sb_status', status);
      await HomeWidget.saveWidgetData<String>('sb_detail', detail);
      await HomeWidget.saveWidgetData<bool>('sb_connected', s.status == AppConnectionStatus.connected);
      await HomeWidget.updateWidget(qualifiedAndroidName: _provider);
    } catch (e) {
      debugPrint('home widget update failed: $e');
    }
  }

  /// Widget shortcuts arrive as syncbridge://open/<route>.
  static void open(Uri? uri, GoRouter router) {
    if (uri == null || uri.host != 'open' || uri.path.isEmpty) return;
    router.go(uri.path);
  }
}
