import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/remote_control/models/remote_command.dart';
import '../../features/remote_control/providers/remote_control_provider.dart';
import '../../features/remote_control/services/remote_command_service.dart';
import '../../core/providers/connection_provider.dart';

class RemoteControlPage extends ConsumerWidget {
  const RemoteControlPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(remoteControlProvider);
    final conn = ref.watch(connectionStateNotifierProvider);
    final isConnected = conn.status == AppConnectionStatus.connected;

    return Scaffold(
      appBar: AppBar(title: const Text('Remote Control')),
      body: isConnected
          ? _RemotePanel(state: state)
          : _DisconnectedState(),
    );
  }
}

// ── Disconnected ────────────────────────────────────────────────────────────

class _DisconnectedState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.link_off_rounded, size: 72, color: cs.outlineVariant),
          const SizedBox(height: 16),
          Text('No device connected',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 8),
          Text('Pair a device to use remote control',
              style: TextStyle(color: cs.outlineVariant)),
        ],
      ),
    );
  }
}

// ── Remote control panel ───────────────────────────────────────────────────

class _RemotePanel extends ConsumerWidget {
  final RemoteControlState state;
  const _RemotePanel({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        // Result banner
        if (state.lastResult != null)
          _ResultBanner(result: state.lastResult!),
        if (state.errorMessage != null)
          _ErrorBanner(message: state.errorMessage!),
        const SizedBox(height: 8),

        // Media controls
        _sectionHeader(theme, 'Media'),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _MediaBtn(
              icon: Icons.skip_previous_rounded,
              label: 'Previous',
              type: RemoteCommandType.mediaPrev,
              isLoading: state.isLoading,
            ),
            _MediaBtn(
              icon: Icons.pause_circle_rounded,
              label: 'Play / Pause',
              type: RemoteCommandType.mediaPlayPause,
              isLoading: state.isLoading,
              size: 64,
            ),
            _MediaBtn(
              icon: Icons.skip_next_rounded,
              label: 'Next',
              type: RemoteCommandType.mediaNext,
              isLoading: state.isLoading,
            ),
          ],
        ),
        const SizedBox(height: 32),

        // Volume controls
        _sectionHeader(theme, 'Volume'),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _CommandButton(
              icon: Icons.volume_down_rounded,
              label: 'Volume −',
              type: RemoteCommandType.volumeDown,
              isLoading: state.isLoading,
            ),
            const SizedBox(width: 16),
            _CommandButton(
              icon: Icons.volume_up_rounded,
              label: 'Volume +',
              type: RemoteCommandType.volumeUp,
              isLoading: state.isLoading,
            ),
          ],
        ),
        const SizedBox(height: 32),

        // System
        _sectionHeader(theme, 'System'),
        const SizedBox(height: 12),
        _CommandButton(
          icon: Icons.lock_rounded,
          label: 'Lock Screen',
          type: RemoteCommandType.lock,
          isLoading: state.isLoading,
          fullWidth: true,
          color: cs.errorContainer,
          foreground: cs.onErrorContainer,
        ),
      ],
    );
  }

  Widget _sectionHeader(ThemeData theme, String title) {
    return Text(
      title.toUpperCase(),
      style: theme.textTheme.labelSmall?.copyWith(
        color: theme.colorScheme.primary,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
      ),
    );
  }
}

// ── Command button ─────────────────────────────────────────────────────────

class _CommandButton extends ConsumerWidget {
  final IconData icon;
  final String label;
  final RemoteCommandType type;
  final bool isLoading;
  final bool fullWidth;
  final Color? color;
  final Color? foreground;

  const _CommandButton({
    required this.icon,
    required this.label,
    required this.type,
    required this.isLoading,
    this.fullWidth = false,
    this.color,
    this.foreground,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final bg = color ?? cs.secondaryContainer;
    final fg = foreground ?? cs.onSecondaryContainer;

    return SizedBox(
      width: fullWidth ? double.infinity : null,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          padding: EdgeInsets.symmetric(
              horizontal: fullWidth ? 24 : 20, vertical: 16),
        ),
        onPressed: isLoading
            ? null
            : () => ref.read(remoteCommandServiceProvider).sendRemote(type),
        icon: Icon(icon),
        label: Text(label),
      ),
    );
  }
}

class _MediaBtn extends ConsumerWidget {
  final IconData icon;
  final String label;
  final RemoteCommandType type;
  final bool isLoading;
  final double size;

  const _MediaBtn({
    required this.icon,
    required this.label,
    required this.type,
    required this.isLoading,
    this.size = 48,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(100),
          onTap: isLoading
              ? null
              : () => ref.read(remoteCommandServiceProvider).sendRemote(type),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: cs.primaryContainer,
            ),
            child: Icon(icon, color: cs.onPrimaryContainer,
                size: size * 0.5),
          ),
        ),
        const SizedBox(height: 6),
        Text(label,
            style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

// ── Banners ────────────────────────────────────────────────────────────────

class _ResultBanner extends StatelessWidget {
  final RemoteCommandResult result;
  const _ResultBanner({required this.result});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: result.success ? cs.primaryContainer : cs.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            result.success ? Icons.check_circle_rounded : Icons.error_rounded,
            color: result.success ? cs.onPrimaryContainer : cs.onErrorContainer,
          ),
          const SizedBox(width: 8),
          Text(
            result.success ? 'Command executed' : result.errorMessage,
            style: TextStyle(
              color: result.success
                  ? cs.onPrimaryContainer
                  : cs.onErrorContainer,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(message, style: TextStyle(color: cs.onErrorContainer)),
    );
  }
}
