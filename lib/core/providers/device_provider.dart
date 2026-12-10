import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../models/trusted_device.dart';
import '../services/trust_store.dart';

class DeviceState {
  const DeviceState({
    required this.discovered,
    required this.trusted,
  });

  final List<TrustedDevice> discovered;
  final List<TrustedDevice> trusted;

  DeviceState copyWith({
    List<TrustedDevice>? discovered,
    List<TrustedDevice>? trusted,
  }) {
    return DeviceState(
      discovered: discovered ?? this.discovered,
      trusted: trusted ?? this.trusted,
    );
  }
}

final trustStoreProvider = Provider<TrustStore>((ref) => TrustStore());

class DeviceNotifier extends StateNotifier<DeviceState> {
  DeviceNotifier(this._trustStore)
      : super(const DeviceState(discovered: <TrustedDevice>[], trusted: <TrustedDevice>[])) {
    loadTrusted();
  }

  final TrustStore _trustStore;

  Future<void> loadTrusted() async {
    final trusted = await _trustStore.getAll();
    state = state.copyWith(trusted: trusted);
  }

  void upsertDiscovered(TrustedDevice device) {
    final next = [
      ...state.discovered.where((candidate) => candidate.id != device.id),
      device,
    ];
    state = state.copyWith(discovered: next);
  }

  Future<void> trustDevice(TrustedDevice device) async {
    final next = [
      ...state.trusted.where((candidate) => candidate.id != device.id),
      device,
    ];
    state = state.copyWith(trusted: next);
    await _trustStore.addDevice(device);
  }

  Future<void> untrustDevice(String id) async {
    final next = state.trusted.where((device) => device.id != id).toList();
    state = state.copyWith(trusted: next);
    await _trustStore.removeDevice(id);
  }
}

final deviceProvider = StateNotifierProvider<DeviceNotifier, DeviceState>((ref) {
  final trustStore = ref.watch(trustStoreProvider);
  return DeviceNotifier(trustStore);
});
