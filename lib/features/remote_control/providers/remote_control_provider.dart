import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/remote_command.dart';

// ── State ──────────────────────────────────────────────────────────────────

class RemoteControlState {
  const RemoteControlState({
    this.pendingRequestId,
    this.lastResult,
    this.isLoading = false,
    this.errorMessage,
  });

  final String? pendingRequestId;
  final RemoteCommandResult? lastResult;
  final bool isLoading;
  final String? errorMessage;

  RemoteControlState copyWith({
    String? pendingRequestId,
    RemoteCommandResult? lastResult,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return RemoteControlState(
      pendingRequestId: pendingRequestId ?? this.pendingRequestId,
      lastResult: lastResult ?? this.lastResult,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

// ── Notifier ───────────────────────────────────────────────────────────────

class RemoteControlNotifier extends Notifier<RemoteControlState> {
  @override
  RemoteControlState build() => const RemoteControlState();

  void setLoading({required String requestId}) {
    state = state.copyWith(
      pendingRequestId: requestId,
      isLoading: true,
      clearError: true,
    );
  }

  void handleResult(RemoteCommandResult result) {
    state = state.copyWith(
      lastResult: result,
      isLoading: false,
      errorMessage: result.success ? null : result.errorMessage,
    );
  }

  void setError(String message) {
    state = state.copyWith(isLoading: false, errorMessage: message);
  }

  void clearLastResult() {
    state = const RemoteControlState();
  }
}

// ── Provider ───────────────────────────────────────────────────────────────

final remoteControlProvider =
    NotifierProvider<RemoteControlNotifier, RemoteControlState>(
  RemoteControlNotifier.new,
);
