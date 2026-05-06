import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../utils/oem/oem_compat_manager.dart';
import '../../app/theme.dart';

class OemPermissionsPage extends ConsumerStatefulWidget {
  const OemPermissionsPage({super.key});

  @override
  ConsumerState<OemPermissionsPage> createState() =>
      _OemPermissionsPageState();
}

class _OemPermissionsPageState extends ConsumerState<OemPermissionsPage>
    with WidgetsBindingObserver {
  OemCompatManager? _manager;
  List<OemPermission>? _permissions;
  final Map<String, bool> _completedMap = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _init() async {
    final mgr = await OemCompatManager.create();
    final perms = mgr.getRequiredPermissions();
    final prefs = await SharedPreferences.getInstance();

    final completed = <String, bool>{};
    for (final p in perms) {
      completed[p.key] = prefs.getBool('oem_perm_${p.key}') ?? false;
    }

    if (mounted) {
      setState(() {
        _manager = mgr;
        _permissions = perms;
        _completedMap.addAll(completed);
        _loading = false;
      });
    }
  }

  /// On returning from system settings, we optimistically mark the current
  /// pending permission as done (since there's no public API to verify).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_loading) {
      _recheckPending();
    }
  }

  Future<void> _recheckPending() async {
    final perms = _permissions;
    if (perms == null) return;
    final prefs = await SharedPreferences.getInstance();

    // Find the first uncompleted permission and mark it done
    for (final p in perms) {
      if (!(_completedMap[p.key] ?? false)) {
        await prefs.setBool('oem_perm_${p.key}', true);
        if (mounted) {
          setState(() => _completedMap[p.key] = true);
        }
        break;
      }
    }
  }

  Future<void> _openPermission(OemPermission perm) async {
    await perm.open();
    // Will be auto-resolved on resume via didChangeAppLifecycleState
  }

  Future<void> _markDone(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('oem_perm_$key', true);
    if (mounted) setState(() => _completedMap[key] = true);
  }

  bool get _allDone {
    final perms = _permissions;
    if (perms == null || perms.isEmpty) return false;
    return perms.every((p) => _completedMap[p.key] ?? false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final mgr = _manager!;
    final perms = _permissions!;

    return Scaffold(
      appBar: AppBar(
        title: Text('${mgr.displayName} Setup'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Header ──────────────────────────────────
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: isDark
                      ? AppGradients.glassDark(cs.primaryContainer)
                      : AppGradients.glassLight(cs.primaryContainer),
                  borderRadius: BorderRadius.circular(20),
                  border:
                      Border.all(color: cs.primary.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: AppGradients.brand,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: cs.primary.withValues(alpha: 0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.shield_rounded,
                          color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('One-Time Setup',
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text(
                            mgr.backgroundKillNote,
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // ── Checklist ────────────────────────────────
              Expanded(
                child: ListView.separated(
                  itemCount: perms.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final perm = perms[i];
                    final done = _completedMap[perm.key] ?? false;
                    return _PermissionItem(
                      perm: perm,
                      isDone: done,
                      onFix: () => _openPermission(perm),
                      onMarkDone: () => _markDone(perm.key),
                    );
                  },
                ),
              ),

              const SizedBox(height: 20),

              // ── Progress ─────────────────────────────────
              _ProgressBar(
                completed: _completedMap.values.where((v) => v).length,
                total: perms.length,
              ),

              const SizedBox(height: 16),

              // ── CTA ──────────────────────────────────────
              SizedBox(
                height: 54,
                child: FilledButton.icon(
                  onPressed: _allDone ? () => context.go('/pairing') : null,
                  icon: const Icon(Icons.check_circle_rounded),
                  label: const Text('All Done — Continue'),
                ),
              ),

              const SizedBox(height: 8),

              TextButton(
                onPressed: () => context.go('/pairing'),
                child: Text(
                  'Skip for now (not recommended)',
                  style: TextStyle(
                    color: cs.onSurfaceVariant.withValues(alpha: 0.6),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Permission Item
// ─────────────────────────────────────────────────────────────────────────────

class _PermissionItem extends StatelessWidget {
  final OemPermission perm;
  final bool isDone;
  final VoidCallback onFix;
  final VoidCallback onMarkDone;

  const _PermissionItem({
    required this.perm,
    required this.isDone,
    required this.onFix,
    required this.onMarkDone,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDone
            ? cs.tertiaryContainer.withValues(alpha: 0.3)
            : cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDone
              ? cs.tertiary.withValues(alpha: 0.4)
              : cs.outlineVariant.withValues(alpha: 0.3),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          // Status icon
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: isDone
                ? Container(
                    key: const ValueKey('done'),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cs.tertiary.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.check_rounded,
                        size: 20, color: cs.tertiary),
                  )
                : Container(
                    key: const ValueKey('pending'),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer.withValues(alpha: 0.5),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(perm.icon,
                        size: 20, color: cs.onPrimaryContainer),
                  ),
          ),
          const SizedBox(width: 14),

          // Labels
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  perm.label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: isDone
                        ? cs.onSurface.withValues(alpha: 0.5)
                        : cs.onSurface,
                    decoration:
                        isDone ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  perm.subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),

          // Action button
          if (!isDone)
            Column(
              children: [
                FilledButton.tonal(
                  onPressed: onFix,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: Size.zero,
                  ),
                  child: const Text('Fix it', style: TextStyle(fontSize: 12)),
                ),
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: onMarkDone,
                  child: Text(
                    'Done ✓',
                    style: TextStyle(
                      fontSize: 11,
                      color: cs.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            )
          else
            Icon(Icons.verified_rounded,
                color: cs.tertiary, size: 22),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Progress Bar
// ─────────────────────────────────────────────────────────────────────────────

class _ProgressBar extends StatelessWidget {
  final int completed;
  final int total;
  const _ProgressBar({required this.completed, required this.total});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final progress = total == 0 ? 0.0 : completed / total;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('$completed of $total completed',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurfaceVariant)),
            Text('${(progress * 100).round()}%',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: cs.primary)),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(100),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            backgroundColor: cs.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(
              completed == total ? cs.tertiary : cs.primary,
            ),
          ),
        ),
      ],
    );
  }
}
