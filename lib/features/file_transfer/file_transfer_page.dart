import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';

class FileTransferPage extends StatelessWidget {
  const FileTransferPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: AppGradients.teal,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.folder_shared_rounded, size: 16, color: Colors.white),
            ),
            const SizedBox(width: 10),
            const Text('File Transfer'),
          ],
        ),
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(24),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // ── Hero ──────────────────────────────────────────
                _buildHero(theme, cs, isDark),
                const SizedBox(height: 32),

                // ── Action Cards ──────────────────────────────────
                Row(
                  children: [
                    Expanded(
                      child: _buildActionCard(
                        context,
                        Icons.send_rounded,
                        'Send Files',
                        'Share to other devices',
                        AppGradients.brand,
                        () => context.go('/file-transfer/send'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildActionCard(
                        context,
                        Icons.file_download_rounded,
                        'Received',
                        'Browse your downloads',
                        AppGradients.teal,
                        () => context.go('/file-transfer/received'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                // ── Recent Activity / Stats ──────────────────────
                Text('Performance', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                _buildStatCard(theme, cs, Icons.speed_rounded, 'Local Network Speed', 'Up to 1.2 Gbps'),
                _buildStatCard(theme, cs, Icons.security_rounded, 'Encryption', 'ECDH + AES-256 Enabled'),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHero(ThemeData theme, ColorScheme cs, bool isDark) {
    return Container(
      height: 180,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark 
            ? [const Color(0xFF0D2929), const Color(0xFF0F172A)] 
            : [const Color(0xFFE0FDFA), const Color(0xFFF0FDFF)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cs.secondary.withValues(alpha: 0.2)),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.flash_on_rounded, size: 48, color: Color(0xFF2DD4BF)),
            const SizedBox(height: 16),
            Text('Ready to Transfer', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            Text('Files are sent directly via local network', style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard(BuildContext context, IconData icon, String title, String subtitle, LinearGradient gradient, VoidCallback onTap) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: gradient,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const SizedBox(height: 16),
            Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(ThemeData theme, ColorScheme cs, IconData icon, String label, String value) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon, color: cs.primary),
        title: Text(label, style: theme.textTheme.bodyMedium),
        trailing: Text(value, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
      ),
    );
  }
}
