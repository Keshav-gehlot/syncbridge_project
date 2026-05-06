import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/pairing_state.dart';

// ── Notifier ───────────────────────────────────────────────────────────────

class PairingNotifier extends Notifier<PairingState> {
  @override
  PairingState build() => const PairingState();

  /// Start mDNS discovery for nearby desktops.
  Future<void> startDiscovery() async {
    state = state.copyWith(step: PairingStep.discovering, clearError: true);
    // TODO: Delegate to DiscoveryService
  }

  void stopDiscovery() {
    if (state.step == PairingStep.discovering) {
      state = state.copyWith(step: PairingStep.idle);
    }
  }

  /// Connect to the given host and begin the key-exchange handshake.
  Future<void> connectToHost(String host, int port) async {
    state = state.copyWith(
      step: PairingStep.connecting,
      desktopHost: host,
      desktopPort: port,
      clearError: true,
    );
    // TODO: Delegate to PairingService
  }

  void handlePairConfirm({required bool accepted}) {
    if (accepted) {
      state = state.copyWith(step: PairingStep.paired);
    } else {
      state = state.copyWith(
        step: PairingStep.failed,
        errorMessage: 'Pairing was rejected by the desktop.',
      );
    }
  }

  void setError(String message) {
    state = state.copyWith(step: PairingStep.failed, errorMessage: message);
  }

  void reset() => state = const PairingState();
}

// ── Provider ───────────────────────────────────────────────────────────────

final pairingProvider =
    NotifierProvider<PairingNotifier, PairingState>(PairingNotifier.new);
