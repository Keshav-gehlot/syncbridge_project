import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/trusted_device.dart';

/// Manages trusted device persistence and verification using flutter_secure_storage
class TrustStore {
  static const String _storageKey = 'syncbridge_trusted_devices';

  final FlutterSecureStorage _storage;

  TrustStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  /// Add or update a trusted device
  Future<void> addDevice(TrustedDevice device) async {
    final devices = await getAll();
    // Remove old entry if exists
    devices.removeWhere((d) => d.id == device.id);
    devices.add(device);
    await _persistDevices(devices);
  }

  /// Check if a device is trusted by both ID and public key fingerprint
  Future<bool> isTrusted(String deviceId, String publicKeyPem) async {
    final devices = await getAll();
    final fingerprint = TrustedDevice.generateFingerprint(publicKeyPem);
    return devices.any(
      (d) => d.id == deviceId && d.fingerprint == fingerprint,
    );
  }

  /// Remove a trusted device by ID
  Future<void> removeDevice(String deviceId) async {
    final devices = await getAll();
    devices.removeWhere((d) => d.id == deviceId);
    await _persistDevices(devices);
  }

  /// Get all trusted devices
  Future<List<TrustedDevice>> getAll() async {
    final json = await _storage.read(key: _storageKey);
    if (json == null) return [];
    try {
      final list = jsonDecode(json) as List<dynamic>;
      return list
          .cast<Map<String, dynamic>>()
          .map(TrustedDevice.fromJson)
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Update the last seen timestamp for a device
  Future<void> updateLastSeen(String deviceId) async {
    final devices = await getAll();
    final index = devices.indexWhere((d) => d.id == deviceId);
    if (index != -1) {
      devices[index] = devices[index].copyWith(lastSeen: DateTime.now());
      await _persistDevices(devices);
    }
  }

  /// Clear all trusted devices
  Future<void> clear() async {
    await _storage.delete(key: _storageKey);
  }

  Future<void> _persistDevices(List<TrustedDevice> devices) async {
    final json = jsonEncode(devices.map((d) => d.toJson()).toList());
    await _storage.write(key: _storageKey, value: json);
  }
}
