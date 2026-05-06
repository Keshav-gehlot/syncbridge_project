import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../models/clipboard_event.dart';
import '../providers/clipboard_history_notifier.dart';
import '../services/clipboard_service.dart';

class ClipboardScreen extends ConsumerStatefulWidget {
  const ClipboardScreen({super.key});

  @override
  ConsumerState<ClipboardScreen> createState() => _ClipboardScreenState();
}

class _ClipboardScreenState extends ConsumerState<ClipboardScreen> {
  bool _autoSync = true;
  bool _bgSync = true;
  String _localContent = '';
  Timer? _pollingTimer;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _refreshLocal();
    _pollingTimer =
        Timer.periodic(const Duration(seconds: 2), (_) => _refreshLocal());
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final prefs = ref.read(sharedPreferencesProvider);
    setState(() {
      _autoSync = prefs.getBool('clipboard_auto_sync') ?? true;
      _bgSync = prefs.getBool('clipboard_bg_sync') ?? true;
    });
  }

  Future<void> _saveSettings(String key, bool val) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(key, val);
  }

  Future<void> _refreshLocal() async {
    final svc = ref.read(clipboardServiceProvider);
    final val = await svc.getLocalClipboard();
    if (mounted && val != null) setState(() => _localContent = val);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isTablet = MediaQuery.sizeOf(context).width >= 600;
    final history = ref.watch(clipboardHistoryProvider);

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: AppGradients.brand,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.content_copy_rounded,
                  size: 16, color: Colors.white),
            ),
            const SizedBox(width: 10),
            const Text('Clipboard Sync'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refreshLocal,
            tooltip: 'Refresh',
          ),
          IconButton(
            icon: const Icon(Icons.delete_sweep_rounded),
            onPressed: () =>
                ref.read(clipboardHistoryProvider.notifier).clearHistory(),
            tooltip: 'Clear history',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.symmetric(
                  horizontal: isTablet ? 32 : 16, vertical: 16),
              children: [
                // ── Sync panels ─────────────────────────────
                if (isTablet)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _LocalPanel(
                          content: _localContent,
                          autoSync: _autoSync,
                          history: history,
                          onRefresh: _refreshLocal,
                        )),
                        const SizedBox(width: 16),
                        Expanded(child: _RemotePanel(history: history,
                            onRefresh: _refreshLocal)),
                      ],
                    ),
                  )
                else ...[
                  _LocalPanel(
                      content: _localContent,
                      autoSync: _autoSync,
                      history: history,
                      onRefresh: _refreshLocal),
                  const SizedBox(height: 16),
                  _RemotePanel(history: history, onRefresh: _refreshLocal),
                ],

                const SizedBox(height: 28),

                // ── History section ────────────────────────
                Row(
                  children: [
                    Text('Sync History',
                        style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700)),
                    const Spacer(),
                    if (history.isNotEmpty)
                      Text('${history.length} items',
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant)),
                  ],
                ),
                const SizedBox(height: 12),
                _HistoryList(history: history),
              ],
            ),
          ),

          // ── Settings bar ────────────────────────────────
          _SettingsBar(
            autoSync: _autoSync,
            bgSync: _bgSync,
            onAutoSyncChanged: (v) {
              setState(() => _autoSync = v);
              _saveSettings('clipboard_auto_sync', v);
            },
            onBgSyncChanged: (v) {
              setState(() => _bgSync = v);
              _saveSettings('clipboard_bg_sync', v);
            },
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
// Local clipboard panel
// ─────────────────────────────────────────────────────────
class _LocalPanel extends ConsumerWidget {
  final String content;
  final bool autoSync;
  final List<ClipboardEvent> history;
  final VoidCallback onRefresh;

  const _LocalPanel({
    required this.content,
    required this.autoSync,
    required this.history,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final lastSent = history
        .where((e) => e.direction == 'android_to_desktop')
        .firstOrNull;
    String timeText = 'Idle';
    if (lastSent != null) {
      final diff = DateTime.now().difference(
          DateTime.fromMillisecondsSinceEpoch(lastSent.timestamp));
      if (diff.inSeconds < 60) {
        timeText = '${diff.inSeconds}s ago';
      } else if (diff.inMinutes < 60) {
        timeText = '${diff.inMinutes}m ago';
      } else {
        timeText = '${diff.inHours}h ago';
      }
    }

    return _GlassCard(
      gradient: isDark
          ? AppGradients.glassDark(cs.surfaceContainerLow)
          : AppGradients.glassLight(Colors.white),
      borderColor: cs.primary.withValues(alpha: 0.2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.smartphone_rounded,
                    size: 18, color: cs.onPrimaryContainer),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('This Device',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 14)),
                    if (autoSync)
                      Text(lastSent == null ? 'Ready to sync' : timeText,
                          style: TextStyle(
                              fontSize: 11, color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
              if (autoSync)
                _PulseDot(color: content.isNotEmpty
                    ? const Color(0xFF22C55E)
                    : cs.outline),
            ],
          ),

          const SizedBox(height: 14),

          // Content preview
          _ContentBox(
            text: content.isEmpty ? 'Clipboard is empty' : content,
            isEmpty: content.isEmpty,
          ),

          const SizedBox(height: 14),

          // Push button
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: const Icon(Icons.upload_rounded, size: 18),
              label: const Text('Push to Desktop'),
              onPressed: content.isEmpty
                  ? null
                  : () {
                      final svc = ref.read(clipboardServiceProvider);
                      svc.handleLocalChange(ClipboardEvent(
                        content: content,
                        format: 'text/plain',
                        timestamp: DateTime.now().millisecondsSinceEpoch,
                        sourceTag: 'manual_push',
                        direction: 'android_to_desktop',
                      ));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('✓ Pushed to Desktop')),
                      );
                    },
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
// Remote clipboard panel
// ─────────────────────────────────────────────────────────
class _RemotePanel extends ConsumerWidget {
  final List<ClipboardEvent> history;
  final VoidCallback onRefresh;

  const _RemotePanel({required this.history, required this.onRefresh});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final latest =
        history.where((e) => e.direction == 'desktop_to_android').firstOrNull;

    return _GlassCard(
      gradient: isDark
          ? AppGradients.glassDark(cs.surfaceContainerLow)
          : AppGradients.glassLight(Colors.white),
      borderColor: cs.secondary.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: cs.secondaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.desktop_windows_rounded,
                    size: 18, color: cs.onSecondaryContainer),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('From Desktop',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14)),
                  Text(
                    latest == null ? 'Nothing received yet' : 'Tap to copy',
                    style: TextStyle(
                        fontSize: 11, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 14),

          _ContentBox(
            text: latest?.content ?? 'No content received',
            isEmpty: latest == null,
          ),

          const SizedBox(height: 14),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copy to Clipboard'),
              onPressed: latest == null
                  ? null
                  : () async {
                      final svc = ref.read(clipboardServiceProvider);
                      await svc.setLocalClipboard(latest.content);
                      onRefresh();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('✓ Copied!')),
                        );
                      }
                    },
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
// History list
// ─────────────────────────────────────────────────────────
class _HistoryList extends StatelessWidget {
  final List<ClipboardEvent> history;
  const _HistoryList({required this.history});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    if (history.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.history_rounded,
                  size: 40, color: cs.onSurfaceVariant.withValues(alpha: 0.3)),
              const SizedBox(height: 8),
              Text('No sync history yet',
                  style: TextStyle(
                      color: cs.onSurfaceVariant.withValues(alpha: 0.5))),
            ],
          ),
        ),
      );
    }

    return Column(
      children: List.generate(history.length, (i) {
        final ev = history[i];
        final isSent = ev.direction == 'android_to_desktop';
        final preview = ev.content.length > 70
            ? '${ev.content.substring(0, 70)}…'
            : ev.content;
        final dt = DateTime.fromMillisecondsSinceEpoch(ev.timestamp);
        final timeStr =
            '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: cs.outlineVariant.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: (isSent ? cs.primary : cs.secondary)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isSent
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded,
                    size: 16,
                    color: isSent ? cs.primary : cs.secondary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 2),
                      Text(
                        '${isSent ? "Sent" : "Received"} · $timeStr',
                        style: TextStyle(
                            fontSize: 11,
                            color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

// ─────────────────────────────────────────────────────────
// Settings bottom bar
// ─────────────────────────────────────────────────────────
class _SettingsBar extends StatelessWidget {
  final bool autoSync;
  final bool bgSync;
  final ValueChanged<bool> onAutoSyncChanged;
  final ValueChanged<bool> onBgSyncChanged;

  const _SettingsBar({
    required this.autoSync,
    required this.bgSync,
    required this.onAutoSyncChanged,
    required this.onBgSyncChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        border: Border(top: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.3))),
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: _ToggleTile(
                label: 'Auto-sync',
                icon: Icons.sync_rounded,
                value: autoSync,
                onChanged: onAutoSyncChanged,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ToggleTile(
                label: 'Background',
                icon: Icons.cloud_sync_rounded,
                value: bgSync,
                onChanged: onBgSyncChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToggleTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _ToggleTile(
      {required this.label,
      required this.icon,
      required this.value,
      required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: value
              ? cs.primaryContainer.withValues(alpha: 0.5)
              : cs.surfaceContainerHighest.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: value
                ? cs.primary.withValues(alpha: 0.3)
                : cs.outlineVariant.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 16,
                color: value ? cs.primary : cs.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: value ? cs.primary : cs.onSurfaceVariant)),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
// Shared UI primitives
// ─────────────────────────────────────────────────────────
class _GlassCard extends StatelessWidget {
  final Widget child;
  final LinearGradient gradient;
  final Color borderColor;

  const _GlassCard({
    required this.child,
    required this.gradient,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _ContentBox extends StatelessWidget {
  final String text;
  final bool isEmpty;
  const _ContentBox({required this.text, required this.isEmpty});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: cs.outlineVariant.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        maxLines: 4,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13.5,
          height: 1.5,
          color: isEmpty
              ? cs.onSurfaceVariant.withValues(alpha: 0.5)
              : cs.onSurface,
          fontStyle: isEmpty ? FontStyle.italic : FontStyle.normal,
        ),
      ),
    );
  }
}

class _PulseDot extends StatefulWidget {
  final Color color;
  const _PulseDot({required this.color});

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1200))
      ..repeat(reverse: true);
    _anim = Tween(begin: 0.4, end: 1.0)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) => Opacity(
        opacity: _anim.value,
        child: Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.5),
                blurRadius: 6,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
