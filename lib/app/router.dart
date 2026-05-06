import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/clipboard/screens/clipboard_screen.dart';
import '../features/file_transfer/screens/file_send_screen.dart';
import '../features/file_transfer/screens/received_files_screen.dart';
import '../features/file_transfer/file_transfer_page.dart';
import '../features/notifications/notifications_page.dart';
import '../features/onboarding/onboarding_page.dart';
import '../features/onboarding/oem_onboarding_page.dart';
import '../features/onboarding/oem_permissions_page.dart';
import '../features/onboarding/vivo_onboarding_page.dart';
import '../features/pairing/screens/pairing_screen.dart';
import '../features/pairing/screens/discovery_screen.dart';
import '../features/pairing/screens/qr_display_screen.dart';
import '../features/pairing/screens/qr_scan_screen.dart';
import '../features/remote_control/remote_control_page.dart';
import '../features/settings/settings_page.dart';
import '../layouts/tablet_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/onboarding',
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingPage(),
        routes: [
          GoRoute(
            path: 'oem',
            builder: (context, state) => const OemPermissionsPage(),
          ),
          GoRoute(
            path: 'oem-legacy',
            builder: (context, state) => const OemOnboardingPage(),
          ),
          GoRoute(
            path: 'vivo',
            builder: (context, state) => const VivoOnboardingPage(),
          ),
        ],
      ),
      GoRoute(
        path: '/pairing',
        builder: (context, state) => const PairingScreen(),
        routes: [
          GoRoute(
            path: 'discovery',
            builder: (context, state) => const DiscoveryScreen(),
          ),
          GoRoute(
            path: 'qr_scan',
            builder: (context, state) => const QrScanScreen(),
          ),
          GoRoute(
            path: 'qr_display',
            builder: (context, state) => const QrDisplayScreen(),
          ),
        ],
      ),
      ShellRoute(
        builder: (context, state, child) => TabletShell(child: child),
        routes: [
          GoRoute(
            path: '/clipboard',
            builder: (context, state) => const ClipboardScreen(),
          ),
          GoRoute(
            path: '/file-transfer',
            builder: (context, state) => const FileTransferPage(),
            routes: [
              GoRoute(
                path: 'send',
                builder: (context, state) => const FileSendScreen(),
              ),
              GoRoute(
                path: 'received',
                builder: (context, state) => const ReceivedFilesScreen(),
              ),
            ],
          ),
          GoRoute(
            path: '/notifications',
            builder: (context, state) => const NotificationsPage(),
          ),
          GoRoute(
            path: '/remote-control',
            builder: (context, state) => const RemoteControlPage(),
          ),
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsPage(),
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(child: Text('Route not found: ${state.uri}')),
    ),
  );
});
