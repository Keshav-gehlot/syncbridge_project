import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../utils/oem/vivo_compat.dart';

class VivoOnboardingPage extends StatelessWidget {
  const VivoOnboardingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vivo/iQOO Setup'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Icon(Icons.warning_amber_rounded, size: 64, color: Colors.orange),
          const SizedBox(height: 16),
          Text(
            'Important Setup Required',
            style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Text(
            'OriginOS aggressively kills background apps to save battery. To keep clipboard sync working, you MUST change the following settings:',
            style: theme.textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          
          _SetupStep(
            icon: Icons.battery_charging_full_rounded,
            title: '1. Disable Battery Restrictions',
            description: 'Set battery optimization to "Don\'t restrict" for SyncBridge.',
            onTap: () => VivoCompat.openBatteryOptimization(),
          ),
          const SizedBox(height: 16),
          
          _SetupStep(
            icon: Icons.autorenew_rounded,
            title: '2. Enable Auto-Start',
            description: 'Allow SyncBridge to start automatically in the background.',
            onTap: () async {
              // We need the package name, but for simplicity we can pass empty string and let the intent open the main purview tab.
              await VivoCompat.openAutoStartPermission('com.syncbridge');
            },
          ),
          const SizedBox(height: 16),
          
          _SetupStep(
            icon: Icons.refresh_rounded,
            title: '3. Allow Background Refresh',
            description: 'Enable "High Background Power Consumption" or Background App Refresh.',
            onTap: () => VivoCompat.openBackgroundAppRefresh(),
          ),
          
          const SizedBox(height: 48),
          FilledButton.icon(
            onPressed: () => context.go('/pairing'),
            icon: const Icon(Icons.check_circle_outline_rounded),
            label: const Text('I have completed the setup'),
          ),
        ],
      ),
    );
  }
}

class _SetupStep extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  const _SetupStep({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Theme.of(context).colorScheme.onPrimaryContainer),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Text(description),
        ),
        trailing: FilledButton.tonal(
          onPressed: onTap,
          child: const Text('Open'),
        ),
      ),
    );
  }
}
