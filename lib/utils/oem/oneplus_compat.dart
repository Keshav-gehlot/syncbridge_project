import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';

class OneplusCompat {
  const OneplusCompat();

  /// Detects if the current device is a OnePlus device
  static Future<bool> isOnePlusDevice() async {
    if (!Platform.isAndroid) return false;

    try {
      final deviceInfo = DeviceInfoPlugin();
      final androidInfo = await deviceInfo.androidInfo;
      final manufacturer = androidInfo.manufacturer.toLowerCase();
      return manufacturer == 'oneplus';
    } catch (_) {
      return false;
    }
  }

  /// Check if device is running OxygenOS 15 (Android 15)
  static Future<bool> isOxygenOS15() async {
    if (!Platform.isAndroid) return false;

    try {
      final deviceInfo = DeviceInfoPlugin();
      final androidInfo = await deviceInfo.androidInfo;
      final release = androidInfo.version.release;
      return release.startsWith('15');
    } catch (_) {
      return false;
    }
  }

  /// Tries to open the OnePlus Auto-Launch Manager
  static Future<void> openAutoLaunchSettings() async {
    if (!Platform.isAndroid) return;

    try {
      // Primary: OxygenOS ChainLaunch Manager
      const intent1 = AndroidIntent(
        action: 'android.intent.action.MAIN',
        package: 'com.oneplus.security',
        componentName: 'com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity',
        flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
      );
      if (await intent1.canResolveActivity() ?? false) {
        await intent1.launch();
        return;
      }

      // Fallback: Standard App Details
      const fallbackIntent = AndroidIntent(
        action: 'android.settings.APPLICATION_DETAILS_SETTINGS',
        data: 'package:com.syncbridge',
        flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
      );
      await fallbackIntent.launch();
    } catch (e) {
      // Ignore
    }
  }

  /// Request Battery Optimization bypass
  static Future<void> requestIgnoreBatteryOptimizations() async {
    if (!Platform.isAndroid) return;

    try {
      // Standard Android popup for battery optimization
      const popupIntent = AndroidIntent(
        action: 'android.settings.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS',
        data: 'package:com.syncbridge',
        flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
      );
      
      // We don't check canResolveActivity for REQUEST_IGNORE_BATTERY_OPTIMIZATIONS 
      // because some OEMs return false even when it works. We just try/catch.
      await popupIntent.launch();
    } catch (e) {
      // Ignore
    }
  }

  /// Open OnePlus "Smart Charging" or Brick Mode settings if present
  static Future<void> openBrickModeSettings() async {
    if (!Platform.isAndroid) return;

    try {
      const intent = AndroidIntent(
        action: 'android.intent.action.MAIN',
        package: 'com.oneplus.brickmode',
        componentName: 'com.oneplus.brickmode.BrickModeActivity',
        flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
      );
      if (await intent.canResolveActivity() ?? false) {
        await intent.launch();
      }
    } catch (e) {
      // Ignore
    }
  }
  /// Open App Info page for manual permissions
  static Future<void> openAppDetails() async {
    if (!Platform.isAndroid) return;
    try {
      const intent = AndroidIntent(
        action: 'android.settings.APPLICATION_DETAILS_SETTINGS',
        data: 'package:com.syncbridge',
        flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
      );
      await intent.launch();
    } catch (_) {}
  }
}
