/// All possible states in the pairing flow.
enum PairingStep {
  idle,
  discovering,
  connecting,
  exchangingKeys,
  waitingForConfirmation,
  paired,
  failed,
}

/// Immutable state snapshot for the pairing screen.
class PairingState {
  const PairingState({
    this.step = PairingStep.idle,
    this.desktopHost,
    this.desktopPort = 8765,
    this.deviceName,
    this.pairingPin,
    this.errorMessage,
  });

  final PairingStep step;
  final String? desktopHost;
  final int desktopPort;
  final String? deviceName;
  final String? pairingPin;
  final String? errorMessage;

  bool get isLoading =>
      step == PairingStep.discovering ||
      step == PairingStep.connecting ||
      step == PairingStep.exchangingKeys ||
      step == PairingStep.waitingForConfirmation;

  PairingState copyWith({
    PairingStep? step,
    String? desktopHost,
    int? desktopPort,
    String? deviceName,
    String? pairingPin,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PairingState(
      step: step ?? this.step,
      desktopHost: desktopHost ?? this.desktopHost,
      desktopPort: desktopPort ?? this.desktopPort,
      deviceName: deviceName ?? this.deviceName,
      pairingPin: pairingPin ?? this.pairingPin,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  String toString() => 'PairingState(step: $step, host: $desktopHost)';
}
