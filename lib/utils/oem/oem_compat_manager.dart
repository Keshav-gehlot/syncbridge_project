import 'dart:io';
import 'package:android_intent_plus/android_intent.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ─────────────────────────────────────────────────────────────────────────────
// OemPermission — a single step in the OEM onboarding checklist
// ─────────────────────────────────────────────────────────────────────────────

class OemPermission {
  const OemPermission({
    required this.key,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.open,
  });

  final String key;
  final String label;
  final String subtitle;
  final IconData icon;
  final Future<void> Function() open;
}

// ─────────────────────────────────────────────────────────────────────────────
// KeepaliveConfig
// ─────────────────────────────────────────────────────────────────────────────

class KeepaliveConfig {
  const KeepaliveConfig({
    required this.heartbeatIntervalMs,
  });

  final int heartbeatIntervalMs;

  static const stock = KeepaliveConfig(heartbeatIntervalMs: 15000);
}

// ─────────────────────────────────────────────────────────────────────────────
// Detected OEM manufacturer
// ─────────────────────────────────────────────────────────────────────────────

enum DeviceOem {
  samsung,
  xiaomi,
  oppo,
  vivo,
  oneplus,
  huawei,
  generic,
}

// ─────────────────────────────────────────────────────────────────────────────
// OemCompatManager
// ─────────────────────────────────────────────────────────────────────────────

class OemCompatManager {
  OemCompatManager._internal({
    required DeviceOem oem,
    required String brand,
  })  : _oem = oem,
        _brand = brand;

  static OemCompatManager? _instance;

  final DeviceOem _oem;
  final String _brand;

  DeviceOem get oem => _oem;
  String get brand => _brand;

  // ── Singleton accessor (non-async, post-init) ───────────────────────────

  static OemCompatManager get instance {
    return _instance ??
        OemCompatManager._internal(oem: DeviceOem.generic, brand: '');
  }

  // ── Factory constructor (async, must be called on startup) ─────────────

  static Future<OemCompatManager> create() async {
    if (_instance != null) return _instance!;

    if (!Platform.isAndroid) {
      _instance =
          OemCompatManager._internal(oem: DeviceOem.generic, brand: 'web');
      return _instance!;
    }

    try {
      final info = await DeviceInfoPlugin().androidInfo;
      final brand = info.brand.toLowerCase();
      final oem = _detectOem(brand);
      _instance = OemCompatManager._internal(oem: oem, brand: brand);
      debugPrint('[OemCompatManager] Detected OEM: $oem (brand: $brand)');
    } catch (e) {
      debugPrint('[OemCompatManager] Detection failed: $e');
      _instance =
          OemCompatManager._internal(oem: DeviceOem.generic, brand: '');
    }

    return _instance!;
  }

  // ── Synchronous init alias (for non-async contexts) ────────────────────

  Future<void> init() async {
    await create();
  }

  // ── Static fallback config for pre-init use ────────────────────────────

  static KeepaliveConfig stockConfig() => KeepaliveConfig.stock;

  // ── Public API ─────────────────────────────────────────────────────────

  bool get needsManualBatteryExemption =>
      _oem == DeviceOem.xiaomi ||
      _oem == DeviceOem.vivo ||
      _oem == DeviceOem.oppo ||
      _oem == DeviceOem.huawei;

  bool get needsAutoStartPermission =>
      _oem == DeviceOem.xiaomi ||
      _oem == DeviceOem.oppo ||
      _oem == DeviceOem.vivo ||
      _oem == DeviceOem.huawei;

  /// Human-readable OEM name for UI display.
  String get displayName => oemDisplayName;

  String get oemDisplayName {
    return switch (_oem) {
      DeviceOem.samsung  => 'Samsung',
      DeviceOem.xiaomi   => 'Xiaomi / MIUI',
      DeviceOem.oppo     => 'OPPO / Realme',
      DeviceOem.vivo     => 'Vivo / iQOO',
      DeviceOem.oneplus  => 'OnePlus / OxygenOS',
      DeviceOem.huawei   => 'Huawei / Honor',
      DeviceOem.generic  => 'Android',
    };
  }

  /// Description of why background-kill is a concern on this OEM.
  String get backgroundKillNote {
    return switch (_oem) {
      DeviceOem.xiaomi   =>
        'MIUI aggressively kills background apps. Follow the steps below to keep SyncBridge alive.',
      DeviceOem.vivo     =>
        'Vivo / Funtouch OS restricts background services. Please grant the required permissions.',
      DeviceOem.oppo     =>
        'ColorOS may stop SyncBridge. Grant auto-start and battery permissions to prevent this.',
      DeviceOem.huawei   =>
        'EMUI / HarmonyOS restricts app activity. Configure the settings below for stable operation.',
      DeviceOem.oneplus  =>
        'OxygenOS may limit background apps in battery-saver mode. Follow these steps for best results.',
      DeviceOem.samsung  =>
        'One UI restricts deep-sleep apps. Add SyncBridge to the unrestricted apps list.',
      DeviceOem.generic  =>
        'Configure battery optimization settings to keep SyncBridge running in the background.',
    };
  }

  /// Ordered checklist of permissions to guide the user through.
  List<OemPermission> getRequiredPermissions() {
    if (!Platform.isAndroid) return [];

    final common = <OemPermission>[
      OemPermission(
        key: 'battery_opt',
        label: 'Disable Battery Optimization',
        subtitle: 'Prevents Android from killing SyncBridge when idle.',
        icon: Icons.battery_saver_rounded,
        open: _openBatteryOptimization,
      ),
    ];

    if (needsAutoStartPermission) {
      common.insert(
        0,
        OemPermission(
          key: 'autostart',
          label: 'Enable Auto-Start',
          subtitle:
              'Allows SyncBridge to restart automatically after reboot or being killed.',
          icon: Icons.play_arrow_rounded,
          open: _openAutoStart,
        ),
      );
    }

    if (_oem == DeviceOem.xiaomi) {
      common.add(OemPermission(
        key: 'miui_lock_recent',
        label: 'Lock App in Recent Apps',
        subtitle: 'Long-press SyncBridge in Recents → lock icon.',
        icon: Icons.lock_clock_rounded,
        open: () async {},
      ));
    }

    if (_oem == DeviceOem.vivo) {
      common.add(OemPermission(
        key: 'vivo_background',
        label: 'Allow Background Power Usage',
        subtitle: 'Settings → Battery → High Background Power → SyncBridge.',
        icon: Icons.power_settings_new_rounded,
        open: _openBatteryOptimization,
      ));
    }

    return common;
  }

  /// Keepalive heartbeat interval tuned per OEM aggressiveness.
  KeepaliveConfig getKeepaliveConfig() {
    return switch (_oem) {
      DeviceOem.xiaomi ||
      DeviceOem.vivo ||
      DeviceOem.oppo ||
      DeviceOem.huawei =>
        const KeepaliveConfig(heartbeatIntervalMs: 8000),
      DeviceOem.oneplus => const KeepaliveConfig(heartbeatIntervalMs: 10000),
      _ => KeepaliveConfig.stock,
    };
  }

  // ── Intent helpers ────────────────────────────────────────────────────

  static Future<void> _openBatteryOptimization() async {
    if (!Platform.isAndroid) return;
    try {
      const intent = AndroidIntent(
        action: 'android.settings.IGNORE_BATTERY_OPTIMIZATION_SETTINGS',
      );
      await intent.launch();
    } catch (_) {
      _openAppSettings();
    }
  }

  static Future<void> _openAutoStart() async {
    if (!Platform.isAndroid) return;
    try {
      const intent = AndroidIntent(
        action: 'android.settings.APPLICATION_DETAILS_SETTINGS',
      );
      await intent.launch();
    } catch (_) {
      _openAppSettings();
    }
  }

  static void _openAppSettings() {
    const AndroidIntent(
      action: 'android.settings.APPLICATION_DETAILS_SETTINGS',
    ).launch();
  }

  // ── Private ────────────────────────────────────────────────────────────

  static DeviceOem _detectOem(String brand) {
    if (brand.contains('samsung')) return DeviceOem.samsung;
    if (brand.contains('xiaomi') ||
        brand.contains('redmi') ||
        brand.contains('poco')) return DeviceOem.xiaomi;
    if (brand.contains('oppo') || brand.contains('realme')) {
      return DeviceOem.oppo;
    }
    if (brand.contains('vivo') || brand.contains('iqoo')) {
      return DeviceOem.vivo;
    }
    if (brand.contains('oneplus')) return DeviceOem.oneplus;
    if (brand.contains('huawei') || brand.contains('honor')) {
      return DeviceOem.huawei;
    }
    return DeviceOem.generic;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Provider
// ─────────────────────────────────────────────────────────────────────────────

final oemCompatManagerProvider =
    FutureProvider<OemCompatManager>((ref) async {
  return OemCompatManager.create();
});
