import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../utils/oem/oem_compat_manager.dart';
import '../../app/theme.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _fadeIn;
  late Animation<Offset> _slideUp;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900));
    _fadeIn = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slideUp = Tween(begin: const Offset(0, 0.12), end: Offset.zero)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _getStarted() async {
    setState(() => _loading = true);
    final mgr = await OemCompatManager.create();
    
    if (mounted) {
      setState(() => _loading = false);
      
      final needsOemSetup = mgr.needsManualBatteryExemption || 
                            mgr.needsAutoStartPermission || 
                            mgr.oem != DeviceOem.generic;
                            
      // Let's route all Android devices through the OEM screen so they can at least see the Battery Optimization toggle.
      // Or just if they have specific permissions. Let's check getRequiredPermissions() length.
      if (mgr.getRequiredPermissions().isNotEmpty) {
        context.go('/onboarding/oem');
      } else {
        context.go('/pairing');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          // Animated gradient background
          _GradientBackground(isDark: isDark),

          SafeArea(
            child: FadeTransition(
              opacity: _fadeIn,
              child: SlideTransition(
                position: _slideUp,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 32, vertical: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Spacer(flex: 2),

                      // ── Hero icon ──────────────────────────
                      Center(
                        child: Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            gradient: AppGradients.brand,
                            borderRadius: BorderRadius.circular(32),
                            boxShadow: [
                              BoxShadow(
                                color: cs.primary.withValues(alpha: 0.4),
                                blurRadius: 32,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: const Icon(Icons.sync_rounded,
                              size: 60, color: Colors.white),
                        ),
                      ),

                      const SizedBox(height: 40),

                      // ── Title ─────────────────────────────
                      Text(
                        'SyncBridge',
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                          color: cs.onSurface,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Clipboard, files, and more — shared\nseamlessly between all your devices.',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: cs.onSurfaceVariant,
                          height: 1.6,
                        ),
                        textAlign: TextAlign.center,
                      ),

                      const SizedBox(height: 48),

                      // ── Feature pills ─────────────────────
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 10,
                        runSpacing: 10,
                        children: const [
                          _FeaturePill(
                              icon: Icons.content_copy_rounded,
                              label: 'Clipboard Sync'),
                          _FeaturePill(
                              icon: Icons.folder_shared_rounded,
                              label: 'File Transfer'),
                          _FeaturePill(
                              icon: Icons.lock_rounded,
                              label: 'End-to-End Encrypted'),
                          _FeaturePill(
                              icon: Icons.wifi_rounded,
                              label: 'Works Offline'),
                        ],
                      ),

                      const Spacer(flex: 3),

                      // ── CTA ───────────────────────────────
                      SizedBox(
                        height: 56,
                        child: FilledButton(
                          onPressed: _loading ? null : _getStarted,
                          style: FilledButton.styleFrom(
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                            padding: EdgeInsets.zero,
                          ),
                          child: _loading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : const Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.center,
                                  children: [
                                    Text('Get Started',
                                        style: TextStyle(
                                            fontSize: 16,
                                            fontWeight:
                                                FontWeight.w700)),
                                    SizedBox(width: 8),
                                    Icon(Icons.arrow_forward_rounded,
                                        size: 18),
                                  ],
                                ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No account required · Local network only',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant
                              .withValues(alpha: 0.6),
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturePill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _FeaturePill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(
            color: cs.primary.withValues(alpha: 0.2), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: cs.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: cs.onPrimaryContainer),
          ),
        ],
      ),
    );
  }
}

class _GradientBackground extends StatefulWidget {
  final bool isDark;
  const _GradientBackground({required this.isDark});

  @override
  State<_GradientBackground> createState() => _GradientBackgroundState();
}

class _GradientBackgroundState extends State<_GradientBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(
                  -1 + _ctrl.value * 0.5, -1 + _ctrl.value * 0.3),
              end: Alignment(1 - _ctrl.value * 0.3, 1),
              colors: widget.isDark
                  ? [
                      const Color(0xFF0A0F1E),
                      Color.lerp(const Color(0xFF1E1B4B),
                          const Color(0xFF0F172A), _ctrl.value)!,
                      const Color(0xFF0A0F1E),
                    ]
                  : [
                      Color.lerp(const Color(0xFFEEF2FF),
                          const Color(0xFFF0FDFF), _ctrl.value)!,
                      const Color(0xFFF8FAFC),
                    ],
            ),
          ),
        );
      },
    );
  }
}
