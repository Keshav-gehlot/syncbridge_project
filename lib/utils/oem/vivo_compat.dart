import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';

class VivoCompat {
  const VivoCompat();

  /// Detects if the current device is a Vivo or iQOO device
  static Future<bool> isVivoDevice() async {
    if (!Platform.isAndroid) return false;

    try {
      final deviceInfo = DeviceInfoPlugin();
      final androidInfo = await deviceInfo.androidInfo;
      final manufacturer = androidInfo.manufacturer.toLowerCase();
      return manufacturer.contains('vivo') || manufacturer.contains('iqoo');
    } catch (_) {
      return false;
    }
  }

  /// Try opening battery optimization deep links
  static Future<void> openBatteryOptimization() async {
    if (!Platform.isAndroid) return;

    try {
      // 1. OriginOS Security Center
      const intent1 = AndroidIntent(
        action: 'android.intent.action.MAIN',
        package: 'com.iqoo.secure',
        componentName: 'com.iqoo.secure.MainActivity',
        flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
      );
      if (await intent1.canResolveActivity() ?? false) {
        await intent1.launch();
        return;
      }

      // 2. Vivo Permission Manager
      const intent2 = AndroidIntent(
        action: 'android.intent.action.MAIN',
        package: 'com.vivo.permissionmanager',
        componentName: 'com.vivo.permissionmanager.activity.PurviewTabActivity',
        flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
      );
      if (await intent2.canResolveActivity() ?? false) {
        await intent2.launch();
        return;
      }

      // 3. Standard Android Fallback
      const fallbackIntent = AndroidIntent(
        action: 'android.settings.IGNORE_BATTERY_OPTIMIZATION_SETTINGS',
        flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
      );
      await fallbackIntent.launch();
    } catch (e) {
      // Ignore
    }
  }

  /// Opens the auto-start permission settings
  static Future<void> openAutoStartPermission(String packageName) async {
    if (!Platform.isAndroid) return;
    try {
      final intent = AndroidIntent(
        action: 'android.intent.action.MAIN',
        package: 'com.iqoo.secure',
        componentName: 'com.iqoo.secure.safeguard.PurviewTabActivity',
        arguments: <String, dynamic>{
          'packagename': packageName,
        },
        flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
      );
      if (await intent.canResolveActivity() ?? false) {
        await intent.launch();
      }
    } catch (e) {
      // Ignore
    }
  }

  /// Opens the background app refresh settings for OriginOS
  static Future<void> openBackgroundAppRefresh() async {
    if (!Platform.isAndroid) return;
    try {
      // OriginOS 3.0+
      const intent1 = AndroidIntent(
        action: 'com.vivo.abe.ACTION_OPEN_CONSTRAINED_BACKGROUND_ACTIVITY',
        flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
      );
      if (await intent1.canResolveActivity() ?? false) {
        await intent1.launch();
        return;
      }

      // Fallback
      const intent2 = AndroidIntent(
        action: 'com.vivo.permissionmanager.action.APP_PERM_EDITOR_BACKGROUND_START',
        flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
      );
      if (await intent2.canResolveActivity() ?? false) {
        await intent2.launch();
      }
    } catch (e) {
      // Ignore
    }
  }
}
