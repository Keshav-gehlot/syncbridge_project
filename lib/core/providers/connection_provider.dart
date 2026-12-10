import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../services/crypto_service.dart';
import '../services/websocket_service.dart';

enum AppConnectionStatus {
  disconnected,
  connecting,
  connected,
  reconnecting,
}

class ConnectionStateModel {
  const ConnectionStateModel({
    required this.status,
    this.devices = const {},
    this.lastError,
  });

  final AppConnectionStatus status;
  final Map<String, AppConnectionStatus> devices;
  final String? lastError;

  ConnectionStateModel copyWith({
    AppConnectionStatus? status,
    Map<String, AppConnectionStatus>? devices,
    String? lastError,
    bool clearError = false,
  }) {
    return ConnectionStateModel(
      status: status ?? this.status,
      devices: devices ?? this.devices,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

class ConnectionStateNotifier extends StateNotifier<ConnectionStateModel> {
  ConnectionStateNotifier()
      : super(const ConnectionStateModel(status: AppConnectionStatus.disconnected));

  void setDeviceStatus(String deviceId, ConnectionState socketState) {
    final Map<String, AppConnectionStatus> newDevices = Map.from(state.devices);
    
    switch (socketState) {
      case ConnectionState.disconnected:
        newDevices.remove(deviceId);
      case ConnectionState.connecting:
        newDevices[deviceId] = AppConnectionStatus.connecting;
      case ConnectionState.connected:
        newDevices[deviceId] = AppConnectionStatus.connected;
      case ConnectionState.reconnecting:
        newDevices[deviceId] = AppConnectionStatus.reconnecting;
    }

    // Calculate summary status:
    // If any are connected -> connected
    // Else if any are connecting/reconnecting -> connecting
    // Else -> disconnected
    AppConnectionStatus summary = AppConnectionStatus.disconnected;
    if (newDevices.values.any((s) => s == AppConnectionStatus.connected)) {
      summary = AppConnectionStatus.connected;
    } else if (newDevices.values.any((s) => 
        s == AppConnectionStatus.connecting || s == AppConnectionStatus.reconnecting)) {
      summary = AppConnectionStatus.connecting;
    }

    state = state.copyWith(
      status: summary,
      devices: newDevices,
      clearError: summary == AppConnectionStatus.connected,
    );
  }

  void setError(String message) {
    state = state.copyWith(lastError: message);
  }
}

final connectionStateNotifierProvider =
    StateNotifierProvider<ConnectionStateNotifier, ConnectionStateModel>((ref) {
  return ConnectionStateNotifier();
});

final connectionProvider = connectionStateNotifierProvider;

final websocketServiceProvider = Provider<WebSocketService>((ref) {
  final service = WebSocketService(CryptoService());
  final subscription = service.connectionState.listen((state) {
    // Note: The socket service currently emits states but we need to know WHICH device.
    // However, the stream just emits states. 
    // We'll update the WebSocketService to emit a tuple (deviceId, state) or similar.
    // For now, we'll use the deviceStates map from the service.
    
    final states = service.deviceStates;
    states.forEach((id, s) {
      ref.read(connectionStateNotifierProvider.notifier).setDeviceStatus(id, s);
    });
  });

  ref.onDispose(() {
    unawaited(subscription.cancel());
    unawaited(service.dispose());
  });

  return service;
});
