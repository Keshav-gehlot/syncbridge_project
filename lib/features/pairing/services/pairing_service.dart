import 'dart:convert';
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/message.dart';
import '../../../core/models/trusted_device.dart';
import '../../../core/services/crypto_service.dart';
import '../../../core/services/trust_store.dart';
import '../../../core/services/websocket_service.dart';
import '../../../core/providers/connection_provider.dart';

/// Pairing flow state machine
enum PairingState {
  idle,
  scanning,
  connecting,
  awaitingConfirm,
  paired,
  failed,
}

/// PairingService handles the QR-initiated pairing flow
class PairingService {
  final CryptoService cryptoService;
  final WebSocketService websocketService;
  final TrustStore trustStore;

  late String _ourDeviceId;
  late String _ourDeviceName;
  Map<String, String>? _ourKeypair; // {privateKeyPem, publicKeyPem}

  final _stateController = StreamController<PairingState>.broadcast();
  final _progressController = StreamController<String>.broadcast();
  final _errorController = StreamController<String>.broadcast();

  Stream<PairingState> get stateStream => _stateController.stream;
  Stream<String> get progressStream => _progressController.stream;
  Stream<String> get errorStream => _errorController.stream;

  PairingService({
    required this.cryptoService,
    required this.websocketService,
    required this.trustStore,
    required String deviceId,
    required String deviceName,
  }) {
    _ourDeviceId = deviceId;
    _ourDeviceName = deviceName;
  }

  /// Initialize: generate keypair if not already done
  Future<void> initialize() async {
    try {
      _ourKeypair = await cryptoService.generateKeypair();
      _emitProgress('Keypair generated');
    } catch (e) {
      _emitError('Failed to generate keypair: $e');
      rethrow;
    }
  }

  /// Initiate pairing from QR code payload
  /// QR contains: {"ip": "...", "port": 8765, "publicKeyPem": "...", "nonce": "..."}
  Future<TrustedDevice?> initiateFromQr(String qrPayload) async {
    _emitState(PairingState.scanning);
    _emitProgress('Parsing QR code...');

    final qrJson = _parseQrPayload(qrPayload);
    return _initiatePairing(
      targetIp: qrJson['ip'] as String,
      targetPort: qrJson['port'] as int,
      theirName: (qrJson['name'] as String?) ?? 'SyncBridge Device',
      nonce: qrJson['nonce'] as String,
      theirQrPublicKeyPem: qrJson['publicKeyPem'] as String,
      fallbackDeviceId: (qrJson['deviceId'] as String?) ?? (qrJson['nonce'] as String),
    );
  }

  /// Initiate pairing directly from LAN discovery without QR.
  Future<TrustedDevice?> initiateFromDiscovery({
    required String ip,
    required int port,
    required String remoteDeviceId,
    required String remoteDeviceName,
  }) {
    final nonce = 'direct-${DateTime.now().microsecondsSinceEpoch}';
    return _initiatePairing(
      targetIp: ip,
      targetPort: port,
      theirName: remoteDeviceName,
      nonce: nonce,
      theirQrPublicKeyPem: '',
      fallbackDeviceId: remoteDeviceId,
    );
  }

  Future<TrustedDevice?> _initiatePairing({
    required String targetIp,
    required int targetPort,
    required String theirName,
    required String nonce,
    required String theirQrPublicKeyPem,
    required String fallbackDeviceId,
  }) async {
    try {
      _emitProgress('Connecting to $targetIp:$targetPort...');
      _emitState(PairingState.connecting);

      // Connect WebSocket and provide the handshake callback
      await websocketService.connect(
        targetIp, 
        targetPort, 
        _ourDeviceId,
      );

      _emitProgress('Sending pair request...');

          // Ensure keypair is initialized before we use it
          if (_ourKeypair == null) {
            await initialize();
          }

          // Set up the listener BEFORE sending the request to prevent race conditions
          final confirmFuture = _waitForPairConfirm(
            timeout: const Duration(seconds: 30),
          );

          // Send PairRequestMessage with our public key
          final pairRequest = PairRequestMessage(
            deviceId: _ourDeviceId,
            timestamp: DateTime.now().millisecondsSinceEpoch,
            deviceName: _ourDeviceName,
            publicKeyPem: _ourKeypair!['publicKeyPem']!,
            nonce: nonce,
          );

          await websocketService.send(pairRequest);

          _emitProgress('Awaiting pair confirmation...');
          _emitState(PairingState.awaitingConfirm);

          // Wait for PairConfirmMessage with timeout
          final pairConfirm = await confirmFuture;

          if (pairConfirm == null || !pairConfirm.accepted) {
            _emitState(PairingState.failed);
            _emitError('Pairing rejected or timed out');
            throw Exception('Pairing rejected');
          }

          final theirPublicKeyPem = pairConfirm.serverPublicKeyPem.isNotEmpty
              ? pairConfirm.serverPublicKeyPem
              : theirQrPublicKeyPem;

          if (theirPublicKeyPem.isEmpty) {
            _emitState(PairingState.failed);
            _emitError('Pairing failed: peer did not provide a public key.');
            throw Exception('No public key provided');
          }

          _emitProgress('Deriving secure session key...');
          final sessionKey = await cryptoService.deriveSessionKey(
            ourPrivateKeyPem: _ourKeypair!['privateKeyPem']!,
            theirPublicKeyPem: theirPublicKeyPem,
          );
          websocketService.setEncryptionKey(sessionKey);
          websocketService.startSession(pairConfirm.deviceId.isNotEmpty ? pairConfirm.deviceId : fallbackDeviceId);

          _emitProgress('Pairing successful!');
          _emitState(PairingState.paired);

          // Persist trusted device identity and key fingerprint.
          final theirFingerprint = TrustedDevice.generateFingerprint(theirPublicKeyPem);
          final theirDeviceId = pairConfirm.deviceId.isNotEmpty
            ? pairConfirm.deviceId
            : fallbackDeviceId;

          final trustedDevice = TrustedDevice(
            id: theirDeviceId,
            name: theirName,
            publicKeyPem: theirPublicKeyPem,
            fingerprint: theirFingerprint,
            pairedAt: DateTime.now(),
            lastSeen: DateTime.now(),
          );

          await trustStore.addDevice(trustedDevice);
          _emitProgress('Device saved to trust store');
      // Pairing is complete, retrieve the device from the store

      // The connect call awaits the handshake, so if we reach here, we are paired!
      final devices = await trustStore.getAll();
      return devices.firstWhere((d) => d.id == (fallbackDeviceId));
    } catch (e) {
      _emitState(PairingState.failed);
      _emitError('Pairing failed: $e');
      await websocketService.disconnect();
      return null;
    }
  }

  /// Wait for PairConfirmMessage with timeout
  Future<PairConfirmMessage?> _waitForPairConfirm({
    required Duration timeout,
  }) async {
    try {
      final confirmFuture = websocketService.messages
          .firstWhere(
            (msg) => msg is PairConfirmMessage,
            orElse: () => throw TimeoutException('Pairing confirmation timeout'),
          )
          .timeout(timeout);

      try {
        final confirm = await confirmFuture as PairConfirmMessage;
        if (confirm.accepted) {
          _emitProgress('Pair confirmation received');
        }
        return confirm;
      } on TimeoutException {
        return null;
      }
    } catch (e) {
      _emitError('Error waiting for confirmation: $e');
      return null;
    }
  }

  Map<String, dynamic> _parseQrPayload(String qrPayload) {
    try {
      final decoded = utf8.decode(base64Decode(qrPayload));
      return Map<String, dynamic>.from(jsonDecode(decoded) as Map<String, dynamic>);
    } on FormatException {
      return Map<String, dynamic>.from(jsonDecode(qrPayload) as Map<String, dynamic>);
    }
  }

  void _emitState(PairingState state) => _stateController.add(state);
  void _emitProgress(String msg) => _progressController.add(msg);
  void _emitError(String msg) => _errorController.add(msg);

  void dispose() {
    _stateController.close();
    _progressController.close();
    _errorController.close();
  }
}

// ==== Riverpod Providers ====

final pairingServiceProvider =
    Provider.family<PairingService, (String deviceId, String deviceName)>(
  (ref, params) {
    final cryptoService = ref.watch(cryptoServiceProvider);
    final websocketService = ref.watch(websocketServiceProvider);
    final trustStore = ref.watch(trustStoreProvider);

    final service = PairingService(
      cryptoService: cryptoService,
      websocketService: websocketService,
      trustStore: trustStore,
      deviceId: params.$1,
      deviceName: params.$2,
    );

    ref.onDispose(() => service.dispose());
    return service;
  },
);

final cryptoServiceProvider = Provider((ref) => CryptoService());
final trustStoreProvider = Provider((ref) => TrustStore());
