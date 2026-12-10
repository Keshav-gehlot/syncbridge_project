import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/theme.dart';
import '../core/providers/connection_provider.dart';
import '../core/services/websocket_server_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Nav config
// ─────────────────────────────────────────────────────────────────────────────

class _NavItem {
  final String route;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _NavItem(this.route, this.icon, this.activeIcon, this.label);
}

const List<_NavItem> _navItems = [
  _NavItem('/clipboard',      Icons.content_copy_outlined,       Icons.content_copy_rounded,       'Clipboard'),
  _NavItem('/file-transfer',  Icons.swap_vert_circle_outlined,   Icons.swap_vert_circle_rounded,   'Transfer'),
  _NavItem('/notifications',  Icons.notifications_none_rounded,  Icons.notifications_rounded,      'Alerts'),
  _NavItem('/remote-control', Icons.gamepad_outlined,            Icons.gamepad_rounded,            'Remote'),
  _NavItem('/settings',       Icons.tune_outlined,               Icons.tune_rounded,               'Settings'),
];

// ─────────────────────────────────────────────────────────────────────────────
// Shell entry point
// ─────────────────────────────────────────────────────────────────────────────

class TabletShell extends ConsumerWidget {
  final Widget child;
  const TabletShell({super.key, required this.child});

  int _activeIndex(BuildContext context) {
    try {
      final loc = GoRouterState.of(context).uri.toString();
      final i = _navItems.indexWhere((n) => loc.startsWith(n.route));
      return i < 0 ? 0 : i;
    } catch (_) {
      return 0;
    }
  }

  void _go(int index, BuildContext context) => context.go(_navItems[index].route);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keep the WebSocket server alive to accept connections
    ref.watch(websocketServerServiceProvider);

    final active = _activeIndex(context);
    final size = MediaQuery.sizeOf(context);
    final orientation = MediaQuery.orientationOf(context);
    final isLandscape = orientation == Orientation.landscape;
    // Show side nav when: tablet landscape, tablet portrait, or wide phone landscape
    final useSideNav = size.width >= 600 || (isLandscape && size.height < 500);

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: useSideNav
          ? _SideNavLayout(
              activeIndex: active,
              onTap: (i) => _go(i, context),
              isWide: size.width >= 900,
              child: child,
            )
          : _BottomNavLayout(
              activeIndex: active,
              onTap: (i) => _go(i, context),
              child: child,
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Layout A: Bottom nav (phones portrait)
// ─────────────────────────────────────────────────────────────────────────────

class _BottomNavLayout extends StatelessWidget {
  final int activeIndex;
  final ValueChanged<int> onTap;
  final Widget child;

  const _BottomNavLayout({
    required this.activeIndex,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final mq = MediaQuery.of(context);
    const barHeight = 68.0;
    final barBottom = mq.padding.bottom + 12;
    final glassBase = isDark ? cs.surfaceContainerHigh : cs.surfaceContainerLowest;

    return Stack(
      children: [
        // Page content runs under the floating bar so the glass has something to
        // frost; the extra bottom inset makes lists pad their last row clear of it.
        Positioned.fill(
          child: MediaQuery(
            data: mq.copyWith(padding: mq.padding.copyWith(bottom: barBottom + barHeight + 12)),
            child: RepaintBoundary(child: child),
          ),
        ),

        // Floating liquid-glass bar: frost + saturation boost, a faint sheen,
        // and a specular rim that is brightest top-left.
        Positioned(
          left: 16,
          right: 16,
          bottom: barBottom,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(barHeight / 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.40 : 0.14),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(barHeight / 2),
              child: BackdropFilter(
                filter: ImageFilter.compose(
                  outer: const ColorFilter.matrix(_saturate),
                  inner: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                ),
                child: CustomPaint(
                  foregroundPainter: _GlassRimPainter(dark: isDark, radius: barHeight / 2),
                  child: Container(
                    height: barHeight,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    // Tint plus a diagonal sheen, as one gradient (BoxDecoration takes colour or gradient, not both).
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: const Alignment(0.2, 1),
                        colors: [
                          Color.alphaBlend(
                            Colors.white.withValues(alpha: isDark ? 0.07 : 0.22),
                            glassBase.withValues(alpha: isDark ? 0.62 : 0.66),
                          ),
                          glassBase.withValues(alpha: isDark ? 0.62 : 0.66),
                        ],
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(_navItems.length, (i) {
                        return _BottomNavItem(
                          item: _navItems[i],
                          isActive: activeIndex == i,
                          onTap: () => onTap(i),
                        );
                      }),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Saturation ×1.5 for whatever shows through the glass.
const List<double> _saturate = <double>[
  1.394, -0.358, -0.036, 0, 0, //
  -0.106, 1.142, -0.036, 0, 0, //
  -0.106, -0.358, 1.464, 0, 0, //
  0, 0, 0, 1, 0, //
];

/// One-pixel rim: bright where light would catch the top-left edge, fading
/// toward the bottom-right, with a fainter return at the far corner.
class _GlassRimPainter extends CustomPainter {
  _GlassRimPainter({required this.dark, required this.radius});

  final bool dark;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final hi = Colors.white.withValues(alpha: dark ? 0.28 : 0.85);
    final lo = Colors.white.withValues(alpha: dark ? 0.05 : 0.22);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [hi, lo, hi.withValues(alpha: hi.a * 0.4)],
        stops: const [0, 0.6, 1],
      ).createShader(rect);
    canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(0.5), Radius.circular(radius)), paint);
  }

  @override
  bool shouldRepaint(_GlassRimPainter old) => old.dark != dark || old.radius != radius;
}

class _BottomNavItem extends StatelessWidget {
  final _NavItem item;
  final bool isActive;
  final VoidCallback onTap;

  const _BottomNavItem({
    required this.item,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutBack,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isActive ? cs.primaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  isActive ? item.activeIcon : item.icon,
                  key: ValueKey(isActive),
                  color: isActive ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                  size: 22,
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                child: isActive
                    ? Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          item.label,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: cs.onPrimaryContainer,
                            letterSpacing: 0.1,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Layout B: Side nav (tablets + landscape phones)
// ─────────────────────────────────────────────────────────────────────────────

class _SideNavLayout extends ConsumerWidget {
  final int activeIndex;
  final ValueChanged<int> onTap;
  final bool isWide; // >= 900 → show labels; else icon-only rail
  final Widget child;

  const _SideNavLayout({
    required this.activeIndex,
    required this.onTap,
    required this.isWide,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final navWidth = isWide ? 260.0 : 72.0;

    final conn = ref.watch(connectionStateNotifierProvider);
    final isConnected = conn.status == AppConnectionStatus.connected;

    return Row(
      children: [
        // ── Side rail ─────────────────────────────────────────
        AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          width: navWidth,
          color: isDark ? cs.surfaceContainerLow : cs.surfaceContainerLowest,
          child: SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 24),

                // Logo
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: isWide ? 20 : 0),
                  child: isWide
                      ? Row(
                          children: [
                            _LogoBadge(isConnected: isConnected, cs: cs),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'SyncBridge',
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      _PulseDot(active: isConnected),
                                      const SizedBox(width: 5),
                                      Text(
                                        isConnected ? 'Connected' : 'Offline',
                                        style: theme.textTheme.labelSmall?.copyWith(
                                          color: isConnected
                                              ? const Color(0xFF10B981)
                                              : cs.onSurfaceVariant,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : Center(child: _LogoBadge(isConnected: isConnected, cs: cs)),
                ),

                const SizedBox(height: 32),

                // Nav items
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: isWide ? 12 : 8),
                    child: Column(
                      children: List.generate(_navItems.length, (i) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: _SideNavItem(
                            item: _navItems[i],
                            isActive: activeIndex == i,
                            isWide: isWide,
                            onTap: () => onTap(i),
                          ),
                        );
                      }),
                    ),
                  ),
                ),

                // Connected device chip (wide only)
                if (isWide && conn.devices.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                    child: _DeviceChip(
                      deviceId: conn.devices.keys.first,
                      status: conn.devices.values.first,
                    ),
                  )
                else
                  const SizedBox(height: 24),
              ],
            ),
          ),
        ),

        // Thin divider line
        VerticalDivider(
          width: 1,
          thickness: 1,
          color: cs.outlineVariant.withValues(alpha: 0.18),
        ),

        // ── Page content ──────────────────────────────────────
        Expanded(
          child: RepaintBoundary(child: child),
        ),
      ],
    );
  }
}

class _SideNavItem extends StatelessWidget {
  final _NavItem item;
  final bool isActive;
  final bool isWide;
  final VoidCallback onTap;

  const _SideNavItem({
    required this.item,
    required this.isActive,
    required this.isWide,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          horizontal: isWide ? 16 : 0,
          vertical: 13,
        ),
        decoration: BoxDecoration(
          color: isActive ? cs.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: isWide
            ? Row(
                children: [
                  Icon(
                    isActive ? item.activeIcon : item.icon,
                    color: isActive ? cs.primary : cs.onSurfaceVariant,
                    size: 22,
                  ),
                  const SizedBox(width: 14),
                  Text(
                    item.label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: isActive ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              )
            : Center(
                child: Icon(
                  isActive ? item.activeIcon : item.icon,
                  color: isActive ? cs.primary : cs.onSurfaceVariant,
                  size: 24,
                ),
              ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared small widgets
// ─────────────────────────────────────────────────────────────────────────────

class _LogoBadge extends StatelessWidget {
  final bool isConnected;
  final ColorScheme cs;
  const _LogoBadge({required this.isConnected, required this.cs});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        gradient: AppGradients.brand,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: cs.primary.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: const Icon(Icons.sync_rounded, color: Colors.white, size: 26),
    );
  }
}

class _DeviceChip extends StatelessWidget {
  final String deviceId;
  final AppConnectionStatus status;
  const _DeviceChip({required this.deviceId, required this.status});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final connected = status == AppConnectionStatus.connected;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: connected ? cs.primaryContainer : cs.surfaceContainerHigh,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.laptop_mac_rounded,
              size: 18,
              color: connected ? cs.onPrimaryContainer : cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Paired Device',
                  style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                ),
                Text(
                  deviceId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PulseDot extends StatefulWidget {
  final bool active;
  const _PulseDot({required this.active});

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.35, end: 1.0)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const activeColor = Color(0xFF10B981);
    final inactiveColor = Theme.of(context).colorScheme.outlineVariant;

    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.active
              ? activeColor.withValues(alpha: _anim.value)
              : inactiveColor,
          boxShadow: widget.active
              ? [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.5 * _anim.value),
                    blurRadius: 6,
                  )
                ]
              : null,
        ),
      ),
    );
  }
}
