import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/keepalive_manager.dart';
import '../../utils/oem/oneplus_compat.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        children: [
          _buildSection(
            theme,
            'Connection',
            [
              _buildSwitchTile(
                theme,
                Icons.wifi_rounded,
                'Auto-connect',
                'Automatically connect to trusted devices',
                true,
                (v) {},
              ),
              _buildSwitchTile(
                theme,
                Icons.lock_rounded,
                'Encrypted Sync',
                'End-to-end encryption for all transfers',
                true,
                null, // Disabled because it's mandatory
              ),
            ],
          ),
          const SizedBox(height: 32),
          _buildSection(
            theme,
            'OEM Optimization',
            [
              ListTile(
                leading: Icon(Icons.flash_on_rounded, color: cs.primary),
                title: const Text('Background Survival'),
                subtitle: const Text('Configure manufacturer-specific rules'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  // Navigate to OEM settings
                },
              ),
              ListTile(
                leading: Icon(Icons.battery_saver_rounded, color: cs.primary),
                title: const Text('Battery Optimization'),
                subtitle: const Text('Exempt SyncBridge from battery limits'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => OneplusCompat.requestIgnoreBatteryOptimizations(),
              ),
            ],
          ),
          const SizedBox(height: 32),
          _buildSection(
            theme,
            'Device Info',
            [
              _buildInfoTile(theme, 'Device Name', 'OnePlus Pad 3'),
              _buildInfoTile(theme, 'Device ID', 'SB-9F22-A100'),
              _buildInfoTile(theme, 'App Version', '1.0.0 (Build 26)'),
            ],
          ),
          const SizedBox(height: 48),
          Center(
            child: TextButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.logout_rounded, color: Colors.red),
              label: const Text('Disconnect All Devices', style: TextStyle(color: Colors.red)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(ThemeData theme, String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, bottom: 8),
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
        ),
        Card(
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildSwitchTile(ThemeData theme, IconData icon, String title, String subtitle, bool value, ValueChanged<bool>? onChanged) {
    return SwitchListTile(
      secondary: Icon(icon, color: theme.colorScheme.primary),
      title: Text(title),
      subtitle: Text(subtitle),
      value: value,
      onChanged: onChanged,
    );
  }

  Widget _buildInfoTile(ThemeData theme, String label, String value) {
    return ListTile(
      title: Text(label),
      trailing: Text(
        value,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
