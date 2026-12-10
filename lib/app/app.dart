import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import '../core/services/websocket_server_service.dart';
import '../core/services/keepalive_manager.dart';
import '../features/clipboard/services/clipboard_service.dart';
import '../features/file_transfer/services/file_transfer_service.dart';
import '../core/constants/keys.dart';
import '../core/providers/connection_provider.dart';
import 'home_widget_sync.dart';
import 'router.dart';
import 'theme.dart';

class SyncBridgeApp extends ConsumerStatefulWidget {
  const SyncBridgeApp({super.key});

  @override
  ConsumerState<SyncBridgeApp> createState() => _SyncBridgeAppState();
}

class _SyncBridgeAppState extends ConsumerState<SyncBridgeApp> {
  late StreamSubscription _intentDataStreamSubscription;
  StreamSubscription<Uri?>? _widgetClicks;

  @override
  void initState() {
    super.initState();

    // Home-screen widget: keep its status current and follow its shortcuts.
    ref.listenManual(connectionStateNotifierProvider, (_, next) => HomeWidgetSync.push(next), fireImmediately: true);
    _widgetClicks = HomeWidget.widgetClicked.listen((uri) => HomeWidgetSync.open(uri, ref.read(appRouterProvider)));
    HomeWidget.initiallyLaunchedFromHomeWidget().then((uri) => HomeWidgetSync.open(uri, ref.read(appRouterProvider)));

    // Listen for shared files while app is running in memory
    _intentDataStreamSubscription = ReceiveSharingIntent.instance.getMediaStream().listen((value) {
      if (value.isNotEmpty) {
        _handleSharedFiles(value);
      }
    }, onError: (err) {
      debugPrint("getIntentDataStream error: $err");
    });

    // Get the media shared to the app when it was closed
    ReceiveSharingIntent.instance.getInitialMedia().then((value) {
      if (value.isNotEmpty) {
        _handleSharedFiles(value);
      }
    });
  }

  void _handleSharedFiles(List<SharedMediaFile> files) {
    // Navigate to FileSendScreen and queue files
    // For now, we'll just print. In a real app, you'd use a provider to queue these.
    debugPrint("Shared files: ${files.map((f) => f.path).join(", ")}");
    
    final router = ref.read(appRouterProvider);
    router.push('/file-transfer/send'); 
  }

  @override
  void dispose() {
    _intentDataStreamSubscription.cancel();
    _widgetClicks?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Initialize services
    ref.watch(websocketServerServiceProvider);
    ref.watch(clipboardServiceProvider);
    ref.watch(keepaliveManagerProvider);
    final fileService = ref.watch(fileTransferServiceProvider);

    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'SyncBridge',
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      routerConfig: router,
      builder: (context, child) {
        return Stack(
          children: [
            child ?? const SizedBox.shrink(),
            _GlobalTransferOverlay(service: fileService),
          ],
        );
      },
    );
  }
}

class _GlobalTransferOverlay extends StatelessWidget {
  final FileTransferService service;

  const _GlobalTransferOverlay({required this.service});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return StreamBuilder<TransferProgress>(
      stream: service.updates,
      builder: (context, snapshot) {
        final incoming = service.activeTransfers.values
            .where((t) => t.direction == TransferDirection.incoming && t.status == TransferStatus.active)
            .toList();

        if (incoming.isEmpty) return const SizedBox.shrink();

        final transfer = incoming.first;

        return Positioned(
          top: MediaQuery.of(context).padding.top + 12,
          left: 12,
          right: 12,
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(16),
            color: cs.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Icon(Icons.download_for_offline_rounded),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Receiving ${transfer.filename}',
                          style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        LinearProgressIndicator(
                          value: transfer.progress,
                          minHeight: 4,
                          backgroundColor: cs.onSecondaryContainer.withValues(alpha: 0.1),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${(transfer.progress * 100).toInt()}%',
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
