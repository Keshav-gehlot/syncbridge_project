import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'vivo_compat.dart';
import 'oneplus_compat.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Enums & Value Objects
// ─────────────────────────────────────────────────────────────────────────────

enum OemType { vivo, iqoo, oneplus, samsung, stock, unknown }

class OemPermission {
  final String key; // unique id for persistence
  final String label;
  final String subtitle;
  final IconData icon;
  final Future<void> Function() open;

  const OemPermission({
    required this.key,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.open,
  });
}

class KeepaliveConfig {
  final bool useAlarmManager;
  final bool useJobScheduler;
  final bool useWorkManager;
  final int heartbeatIntervalMs;

  const KeepaliveConfig({
    this.useAlarmManager = false,
    this.useJobScheduler = false,
    this.useWorkManager = true,
    this.heartbeatIntervalMs = 120000,
  });

  /// Vivo/iQOO — most aggressive: alarm + workmanager at 45s
  static const vivo = KeepaliveConfig(
    useAlarmManager: true,
    useJobScheduler: false,
    useWorkManager: true,
    heartbeatIntervalMs: 45000,
  );

  /// OnePlus OxygenOS — job + workmanager at 60s
  static const oneplus = KeepaliveConfig(
    useAlarmManager: false,
    useJobScheduler: true,
    useWorkManager: true,
    heartbeatIntervalMs: 60000,
  );

  /// Stock Android — minimal: workmanager at 2 minutes
  static const stock = KeepaliveConfig(
    useAlarmManager: false,
    useJobScheduler: false,
    useWorkManager: true,
    heartbeatIntervalMs: 120000,
  );

  Map<String, dynamic> toMap() => {
        'useAlarmManager': useAlarmManager,
        'useJobScheduler': useJobScheduler,
        'useWorkManager': useWorkManager,
        'heartbeatIntervalMs': heartbeatIntervalMs,
      };
}

// ─────────────────────────────────────────────────────────────────────────────
// OemCompatManager
// ─────────────────────────────────────────────────────────────────────────────

class OemCompatManager {
  OemCompatManager._(this.oemType);

  final OemType oemType;

  // ── Detection ─────────────────────────────────────────────────────────────

  static Future<OemType> detectOem() async {
    if (!Platform.isAndroid) return OemType.stock;
    try {
      final info = DeviceInfoPlugin();
      final android = await info.androidInfo;
      final mfr = android.manufacturer.toLowerCase().trim();
      final model = android.model.toLowerCase().trim();

      if (mfr.contains('vivo')) {
        // iQOO is a Vivo sub-brand — phones report "vivo" as manufacturer
        // but model starts with "iQOO" or "V" with iQOO in the model name
        if (model.contains('iqoo') || model.startsWith('iq')) {
          return OemType.iqoo;
        }
        return OemType.vivo;
      }
      if (mfr == 'oneplus') return OemType.oneplus;
      if (mfr == 'samsung') return OemType.samsung;
      return OemType.stock;
    } catch (_) {
      return OemType.unknown;
    }
  }

  static Future<OemCompatManager> create() async {
    final oem = await detectOem();
    return OemCompatManager._(oem);
  }

  static OemCompatManager stockConfig() => OemCompatManager._(OemType.stock);

  // ── Display helpers ───────────────────────────────────────────────────────

  String get displayName {
    return switch (oemType) {
      OemType.vivo => 'Vivo',
      OemType.iqoo => 'iQOO',
      OemType.oneplus => 'OnePlus',
      OemType.samsung => 'Samsung',
      OemType.stock => 'Android',
      OemType.unknown => 'Your Device',
    };
  }

  String get backgroundKillNote {
    return switch (oemType) {
      OemType.vivo || OemType.iqoo =>
        'OriginOS aggressively kills background services. All three settings below are required for reliable clipboard sync.',
      OemType.oneplus =>
        'OxygenOS 15 has strict auto-launch and background activity restrictions. Enable all settings below.',
      OemType.samsung =>
        'One UI may restrict background activity. Enable the settings below for best performance.',
      _ =>
        'Your device may restrict background services. Enable the settings below for best performance.',
    };
  }

  bool get requiresOemSetup =>
      oemType == OemType.vivo ||
      oemType == OemType.iqoo ||
      oemType == OemType.oneplus;

  // ── Permission list ───────────────────────────────────────────────────────

  List<OemPermission> getRequiredPermissions() {
    return switch (oemType) {
      OemType.vivo || OemType.iqoo => [
          OemPermission(
            key: 'battery_opt',
            label: 'Disable Battery Restrictions',
            subtitle: 'Set to "Don\'t restrict" in OriginOS Security Center',
            icon: Icons.battery_charging_full_rounded,
            open: VivoCompat.openBatteryOptimization,
          ),
          OemPermission(
            key: 'auto_start',
            label: 'Enable Auto-Start',
            subtitle: 'Allow SyncBridge to start in the background after reboot',
            icon: Icons.autorenew_rounded,
            open: () => VivoCompat.openAutoStartPermission('com.syncbridge'),
          ),
          OemPermission(
            key: 'bg_refresh',
            label: 'Allow Background Refresh',
            subtitle: 'Enable background app refresh in OriginOS',
            icon: Icons.refresh_rounded,
            open: VivoCompat.openBackgroundAppRefresh,
          ),
        ],
      OemType.oneplus => [
          OemPermission(
            key: 'battery_opt',
            label: 'Disable Battery Optimization',
            subtitle: 'Allow sync to run in background',
            icon: Icons.battery_saver_rounded,
            open: OneplusCompat.requestIgnoreBatteryOptimizations,
          ),
          OemPermission(
            key: 'notifications',
            label: 'Allow Notifications',
            subtitle: 'Ensures the foreground service is visible to the system',
            icon: Icons.notifications_active_rounded,
            open: OneplusCompat.openAppDetails,
          ),
          OemPermission(
            key: 'auto_start',
            label: 'Enable Auto-Launch',
            subtitle: 'Find SyncBridge in OxygenOS Auto-Launch Manager',
            icon: Icons.autorenew_rounded,
            open: OneplusCompat.openAutoLaunchSettings,
          ),
          OemPermission(
            key: 'bg_activity',
            label: 'Allow Background Activity',
            subtitle: 'Permit background starts in App Details',
            icon: Icons.refresh_rounded,
            open: OneplusCompat.openAutoLaunchSettings,
          ),
        ],
      _ => [
          OemPermission(
            key: 'battery_opt',
            label: 'Disable Battery Optimization',
            subtitle: 'Prevent Android from restricting SyncBridge',
            icon: Icons.battery_charging_full_rounded,
            open: OneplusCompat.requestIgnoreBatteryOptimizations,
          ),
          OemPermission(
            key: 'notifications',
            label: 'Allow Notifications',
            subtitle: 'Required for keeping the sync service running',
            icon: Icons.notifications_active_rounded,
            open: OneplusCompat.openAppDetails,
          ),
        ],
    };
  }

  // ── Settings launchers ────────────────────────────────────────────────────

  Future<void> openAutoStartSettings() async {
    return switch (oemType) {
      OemType.vivo || OemType.iqoo =>
        VivoCompat.openAutoStartPermission('com.syncbridge'),
      OemType.oneplus => OneplusCompat.openAutoLaunchSettings(),
      _ => OneplusCompat.openAutoLaunchSettings(), // uses app-details fallback
    };
  }

  Future<void> openBatteryOptimizationSettings() async {
    return switch (oemType) {
      OemType.vivo || OemType.iqoo => VivoCompat.openBatteryOptimization(),
      _ => OneplusCompat.requestIgnoreBatteryOptimizations(),
    };
  }

  // ── Keepalive config ──────────────────────────────────────────────────────

  KeepaliveConfig getKeepaliveConfig() {
    return switch (oemType) {
      OemType.vivo || OemType.iqoo => KeepaliveConfig.vivo,
      OemType.oneplus => KeepaliveConfig.oneplus,
      _ => KeepaliveConfig.stock,
    };
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Riverpod Provider
// ─────────────────────────────────────────────────────────────────────────────

final oemCompatManagerProvider =
    FutureProvider<OemCompatManager>((ref) async {
  return OemCompatManager.create();
});
