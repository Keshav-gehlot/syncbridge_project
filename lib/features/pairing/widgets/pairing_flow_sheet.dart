import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/pairing_service.dart';

class PairingFlowSheet extends ConsumerStatefulWidget {
  const PairingFlowSheet({
    super.key,
    required this.onStartPairing,
    required this.onSuccess,
    required this.onError,
  });

  final Future<void> Function(PairingService pairingService) onStartPairing;
  final VoidCallback onSuccess;
  final void Function(String error) onError;

  @override
  ConsumerState<PairingFlowSheet> createState() => _PairingFlowSheetState();
}

class _PairingFlowSheetState extends ConsumerState<PairingFlowSheet> {
  String _currentProgress = 'Initializing...';
  String? _currentError;
  PairingState _currentState = PairingState.idle;

  @override
  void initState() {
    super.initState();
    _startPairing();
  }

  Future<void> _startPairing() async {
    final identity = await _resolveDeviceIdentity();
    final deviceId = identity.$1;
    final deviceName = identity.$2;

    final pairingService = ref.read(pairingServiceProvider((deviceId, deviceName)));

    // Ensure keypair is generated before proceeding
    await pairingService.initialize();

    pairingService.progressStream.listen((progress) {
      if (!mounted) return;
      setState(() => _currentProgress = progress);
    });

    pairingService.errorStream.listen((error) {
      if (!mounted) return;
      setState(() => _currentError = error);
      widget.onError(error);
    });

    pairingService.stateStream.listen((state) {
      if (!mounted) return;
      setState(() => _currentState = state);
      if (state == PairingState.paired) {
        Future.delayed(const Duration(seconds: 1), widget.onSuccess);
      }
    });

    try {
      await widget.onStartPairing(pairingService);
    } catch (e) {
      widget.onError(e.toString());
    }
  }

  Future<(String, String)> _resolveDeviceIdentity() async {
    final deviceInfo = DeviceInfoPlugin();
    try {
      if (kIsWeb) {
        final webBrowserInfo = await deviceInfo.webBrowserInfo;
        final id = webBrowserInfo.vendor ?? 'web-id';
        final name = webBrowserInfo.browserName.name;
        return (id, name.isNotEmpty ? name : 'Web Browser');
      } else if (Platform.isAndroid) {
        final android = await deviceInfo.androidInfo;
        final id = android.id.isNotEmpty ? android.id : '${android.brand}-${android.model}';
        final name = '${android.brand} ${android.model}'.trim();
        return (id, name.isNotEmpty ? name : 'Android Device');
      } else {
        final hostname = Platform.localHostname;
        return (hostname, hostname);
      }
    } catch (_) {
      return ('unknown-device', 'Unknown Device');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSuccess = _currentState == PairingState.paired;
    final isError = _currentError != null;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isSuccess)
            const Icon(Icons.check_circle, size: 64, color: Colors.green)
          else if (isError)
            const Icon(Icons.error_outline, size: 64, color: Colors.red)
          else
            const SizedBox(
              width: 64,
              height: 64,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
          const SizedBox(height: 16),
          Text(
            isSuccess
                ? 'Pairing Successful'
                : isError
                    ? 'Pairing Failed'
                    : 'Pairing...',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            isError ? _currentError! : _currentProgress,
            style: TextStyle(
              fontSize: 14,
              color: isError ? Colors.red : Colors.grey,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Text(
            'State: ${_currentState.name.toUpperCase()}',
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
