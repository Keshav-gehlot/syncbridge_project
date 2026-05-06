import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Pairing hub screen — adaptive for phone and tablet
class PairingScreen extends StatelessWidget {
  const PairingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pair Devices'),
        centerTitle: true,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 600) {
            return const _TabletLayout();
          }
          return const _PhoneLayout();
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
// Phone layout — stacked list
// ─────────────────────────────────────────────────────────
class _PhoneLayout extends StatelessWidget {
  const _PhoneLayout();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.link_rounded,
                size: 64, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 24),
            Text(
              'Connect to Another Device',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Choose a pairing method to get started',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 48),
            ..._pairingCards(context),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
// Tablet / wide layout — split panel (OnePlus Pad 3 etc.)
// ─────────────────────────────────────────────────────────
class _TabletLayout extends StatelessWidget {
  const _TabletLayout();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Left panel: pairing methods ──
        Expanded(
          flex: 5,
          child: Container(
            decoration: BoxDecoration(
              color: colorScheme.surface,
              border: Border(
                right: BorderSide(color: colorScheme.outlineVariant),
              ),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.link_rounded, size: 48, color: colorScheme.primary),
                  const SizedBox(height: 20),
                  Text(
                    'Connect a Device',
                    style: theme.textTheme.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Choose a pairing method to get started',
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 40),
                  ..._pairingCards(context),
                ],
              ),
            ),
          ),
        ),

        // ── Right panel: connection status ──
        Expanded(
          flex: 4,
          child: Container(
            color: colorScheme.surfaceContainerLow,
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Connection Status',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 24),
                _StatusCard(
                  icon: Icons.devices_rounded,
                  title: 'No devices paired',
                  subtitle: 'Pair a device using the methods on the left.',
                  color: colorScheme.outline,
                ),
                const SizedBox(height: 12),
                _StatusCard(
                  icon: Icons.sync_rounded,
                  title: 'Clipboard Sync',
                  subtitle: 'Will activate once a device is paired.',
                  color: colorScheme.outline,
                ),
                const SizedBox(height: 12),
                _StatusCard(
                  icon: Icons.folder_shared_rounded,
                  title: 'File Transfer',
                  subtitle: 'Send & receive files once paired.',
                  color: colorScheme.outline,
                ),
                const Spacer(),
                // Network info footer
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded,
                          color: colorScheme.primary, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Make sure both devices are on the same Wi-Fi network for discovery to work.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────
// Shared widgets & helpers
// ─────────────────────────────────────────────────────────
class _StatusCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  const _StatusCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          subtitle,
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

List<Widget> _pairingCards(BuildContext context) {
  return [
    _PairingMethodCard(
      icon: Icons.wifi,
      title: 'Discover on Network',
      subtitle: 'Find devices on your local network',
      onTap: () => context.push('/pairing/discovery'),
    ),
    const SizedBox(height: 16),
    _PairingMethodCard(
      icon: Icons.qr_code_scanner,
      title: 'Scan QR Code',
      subtitle: 'Scan a QR code from another device',
      onTap: () => context.push('/pairing/qr_scan'),
    ),
    const SizedBox(height: 16),
    _PairingMethodCard(
      icon: Icons.qr_code_2,
      title: 'Show QR Code',
      subtitle: 'Display QR code for others to scan',
      onTap: () => context.push('/pairing/qr_display'),
    ),
  ];
}

class _PairingMethodCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _PairingMethodCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 480),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color:
                        theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon,
                      size: 28, color: theme.colorScheme.primary),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded,
                    color: theme.colorScheme.outline),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
