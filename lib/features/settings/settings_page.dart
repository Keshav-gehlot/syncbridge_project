import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/connection_provider.dart';
import '../../features/settings/models/app_settings.dart';
import '../../features/settings/providers/settings_provider.dart';
import '../../utils/oem/oem_compat_manager.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final settings = ref.watch(settingsSyncProvider);
    final conn = ref.watch(connectionStateNotifierProvider);
    final isConnected = conn.status == AppConnectionStatus.connected;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        children: [
          // ── Connection ──────────────────────────────────────
          _section(theme, 'Connection', [
            ListTile(
              leading: Icon(Icons.qr_code_scanner_rounded, color: cs.primary),
              title: const Text('Pair New Device'),
              subtitle: const Text('Connect via QR code or local network'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/pairing'),
            ),
            const Divider(height: 1),
            SwitchListTile(
              secondary: Icon(Icons.wifi_rounded, color: cs.primary),
              title: const Text('Auto-Reconnect'),
              subtitle: const Text('Reconnect when connection drops'),
              value: settings.autoReconnect,
              onChanged: (v) => _update(ref, settings.copyWith(autoReconnect: v)),
            ),
            SwitchListTile(
              secondary: Icon(Icons.lock_rounded, color: cs.primary),
              title: const Text('End-to-End Encryption'),
              subtitle: const Text('AES-256-GCM for all transfers'),
              value: true,
              onChanged: null, // mandatory — always on
            ),
            _infoTile(theme, 'Connection Status',
                isConnected ? 'Connected' : 'Offline',
                isConnected ? Colors.green : cs.error),
            if (conn.devices.isNotEmpty)
              _infoTile(theme, 'Paired Devices',
                  '${conn.devices.length} device(s)', null),
          ]),
          const SizedBox(height: 24),

          // ── Sync Features ───────────────────────────────────
          _section(theme, 'Sync Features', [
            SwitchListTile(
              secondary: Icon(Icons.content_copy_rounded, color: cs.primary),
              title: const Text('Clipboard Sync'),
              subtitle: const Text('Sync clipboard between devices'),
              value: settings.clipboardSyncEnabled,
              onChanged: (v) =>
                  _update(ref, settings.copyWith(clipboardSyncEnabled: v)),
            ),
            SwitchListTile(
              secondary: Icon(Icons.notifications_rounded, color: cs.primary),
              title: const Text('Notification Mirror'),
              subtitle: const Text('Mirror phone notifications on desktop'),
              value: settings.notificationMirrorEnabled,
              onChanged: (v) =>
                  _update(ref, settings.copyWith(notificationMirrorEnabled: v)),
            ),
            SwitchListTile(
              secondary: Icon(Icons.download_rounded, color: cs.primary),
              title: const Text('Transfer Notifications'),
              subtitle: const Text('Show alerts for received files'),
              value: settings.showTransferNotifications,
              onChanged: (v) =>
                  _update(ref, settings.copyWith(showTransferNotifications: v)),
            ),
          ]),
          const SizedBox(height: 24),

          // ── OEM ─────────────────────────────────────────────
          _section(theme, 'OEM Optimization', [
            ListTile(
              leading: Icon(Icons.flash_on_rounded, color: cs.primary),
              title: const Text('Background Survival'),
              subtitle: Text(
                'Manufacturer: ${OemCompatManager.instance.oemDisplayName}',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.go('/onboarding/oem'),
            ),
          ]),
          const SizedBox(height: 24),

          // ── Device Info ─────────────────────────────────────
          _section(theme, 'About', [
            _infoTile(theme, 'App Version', '1.0.0 (Build 26)', null),
            _infoTile(
              theme,
              'OEM',
              OemCompatManager.instance.oemDisplayName,
              null,
            ),
          ]),
          const SizedBox(height: 40),

          // ── Danger zone ─────────────────────────────────────
          Center(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: cs.error,
                side: BorderSide(color: cs.error.withValues(alpha: 0.5)),
              ),
              onPressed: () {
                ref.read(websocketServiceProvider).disconnect();
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Disconnect All Devices'),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  void _update(WidgetRef ref, AppSettings updated) {
    ref.read(settingsProvider.notifier).save(updated);
  }

  Widget _section(ThemeData theme, String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
        ),
        Card(child: Column(children: children)),
      ],
    );
  }

  Widget _infoTile(
      ThemeData theme, String label, String value, Color? valueColor) {
    return ListTile(
      title: Text(label),
      trailing: Text(
        value,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: valueColor ?? theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
