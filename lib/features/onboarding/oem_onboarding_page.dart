import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../utils/oem/vivo_compat.dart';
import '../../utils/oem/oneplus_compat.dart';

enum _OemType { vivo, oneplus, unknown }

class OemOnboardingPage extends StatefulWidget {
  const OemOnboardingPage({super.key});

  @override
  State<OemOnboardingPage> createState() => _OemOnboardingPageState();
}

class _OemOnboardingPageState extends State<OemOnboardingPage>
    with WidgetsBindingObserver {
  _OemType _oemType = _OemType.unknown;
  int _setupStep = 0;
  bool _isLoading = true;

  // Steps: 0 = idle, 1 = battery done, 2 = auto-start done, 3 = bg refresh done => complete
  static const int _totalSteps = 3;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _detectDevice();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// When user returns from a system settings screen, automatically advance
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _setupStep > 0 && _setupStep < _totalSteps) {
      _advanceStep();
    }
  }

  Future<void> _detectDevice() async {
    final isVivo = await VivoCompat.isVivoDevice();
    final isOneplus = await OneplusCompat.isOnePlusDevice();
    if (mounted) {
      setState(() {
        _oemType = isVivo
            ? _OemType.vivo
            : isOneplus
                ? _OemType.oneplus
                : _OemType.unknown;
        _isLoading = false;
      });
    }
  }

  String get _oemName {
    return switch (_oemType) {
      _OemType.vivo => 'Vivo/iQOO',
      _OemType.oneplus => 'OnePlus',
      _OemType.unknown => 'Your Device',
    };
  }

  String get _oemDescription {
    return switch (_oemType) {
      _OemType.vivo =>
        'OriginOS aggressively kills background apps. Complete these steps to keep clipboard sync alive.',
      _OemType.oneplus =>
        'OxygenOS 15 has strict auto-launch and battery restrictions. Complete these steps to keep SyncBridge running.',
      _OemType.unknown =>
        'Your device may restrict background services. Complete these steps for best performance.',
    };
  }

  Future<void> _startAutomatedSetup() async {
    setState(() => _setupStep = 1);
    await _openCurrentStep();
  }

  Future<void> _openCurrentStep() async {
    switch (_setupStep) {
      case 1:
        // Step 1: Battery optimization (uses system popup — returns immediately)
        if (_oemType == _OemType.vivo) {
          await VivoCompat.openBatteryOptimization();
        } else if (_oemType == _OemType.oneplus) {
          await OneplusCompat.requestIgnoreBatteryOptimizations();
        }
        // After system popup closes, advance step directly for battery (popup returns control)
        _advanceStep();
      case 2:
        // Step 2: Auto-start permission (opens external settings screen, advance on resume)
        if (_oemType == _OemType.vivo) {
          await VivoCompat.openAutoStartPermission('com.syncbridge');
        } else if (_oemType == _OemType.oneplus) {
          await OneplusCompat.openAutoLaunchSettings();
        }
      case 3:
        // Step 3: Background refresh (opens external settings screen, advance on resume)
        if (_oemType == _OemType.vivo) {
          await VivoCompat.openBackgroundAppRefresh();
        }
        // OnePlus uses AppDetails for background activity — open those
        else if (_oemType == _OemType.oneplus) {
          await OneplusCompat.openAutoLaunchSettings();
        }
    }
  }

  void _advanceStep() {
    if (_setupStep >= _totalSteps) {
      // All done — go to pairing
      if (mounted) context.go('/pairing');
      return;
    }
    setState(() => _setupStep++);
    _openCurrentStep();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final stepTitles = [
      '1. Disable Battery Restrictions',
      '2. Enable Auto-Start',
      '3. Allow Background Activity',
    ];
    final stepDescriptions = [
      'Allow SyncBridge to bypass battery optimization so it is never killed.',
      'Permit SyncBridge to launch itself in the background after a reboot.',
      'Enable background activity so clipboard sync works when the screen is off.',
    ];
    final stepIcons = [
      Icons.battery_charging_full_rounded,
      Icons.autorenew_rounded,
      Icons.refresh_rounded,
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text('$_oemName Setup'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Icon(Icons.shield_outlined, size: 64, color: colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              'One-Time Setup Required',
              style: theme.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              _oemDescription,
              style: theme.textTheme.bodyLarge
                  ?.copyWith(color: colorScheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),

            // Progress steps
            ...List.generate(_totalSteps, (index) {
              final stepNumber = index + 1;
              final isDone = _setupStep > stepNumber;
              final isCurrent = _setupStep == stepNumber;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _StepTile(
                  icon: stepIcons[index],
                  title: stepTitles[index],
                  description: stepDescriptions[index],
                  isDone: isDone,
                  isCurrent: isCurrent,
                ),
              );
            }),

            const Spacer(),

            // CTA button
            if (_setupStep == 0)
              FilledButton.icon(
                onPressed: _startAutomatedSetup,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Start Automated Setup'),
              )
            else if (_setupStep < _totalSteps)
              Column(
                children: [
                  // Progress indicator
                  LinearProgressIndicator(
                    value: _setupStep / _totalSteps,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Step $_setupStep of $_totalSteps — Follow the instructions in the settings screen, then come back here.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _advanceStep,
                    child: const Text('I\'ve done it — next step'),
                  ),
                ],
              )
            else
              FilledButton.icon(
                onPressed: () => context.go('/pairing'),
                icon: const Icon(Icons.check_circle_outline_rounded),
                label: const Text('Setup Complete — Continue'),
              ),
          ],
        ),
      ),
    );
  }
}

class _StepTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final bool isDone;
  final bool isCurrent;

  const _StepTile({
    required this.icon,
    required this.title,
    required this.description,
    required this.isDone,
    required this.isCurrent,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = isDone
        ? colorScheme.tertiary
        : isCurrent
            ? colorScheme.primary
            : colorScheme.onSurface.withValues(alpha: 0.3);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isCurrent
            ? colorScheme.primaryContainer.withValues(alpha: 0.4)
            : colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isCurrent ? colorScheme.primary : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isDone ? Icons.check_rounded : icon,
              color: color,
              size: 22,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isDone
                        ? colorScheme.onSurface.withValues(alpha: 0.5)
                        : null,
                    decoration:
                        isDone ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
