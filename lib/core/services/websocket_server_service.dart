import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/io.dart';
import 'package:device_info_plus/device_info_plus.dart';

import '../models/message.dart';
import '../models/trusted_device.dart';
import '../providers/connection_provider.dart';
import 'crypto_service.dart';
import 'trust_store.dart';
import 'websocket_service.dart';

class WebSocketServerService {
  WebSocketServerService({
    required this.cryptoService,
    required this.trustStore,
    required this.webSocketService,
  }) {
    _initDeviceIdentity();
    _startServer();
    _listenForPairingRequests();
  }

  final CryptoService cryptoService;
  final TrustStore trustStore;
  final WebSocketService webSocketService;

  HttpServer? _server;
  StreamSubscription<SyncMessage>? _messageSubscription;
  String _ourDeviceId = 'initializing...';
  
  bool isPairingModeActive = false;

  void setPairingMode(bool active) {
    isPairingModeActive = active;
    debugPrint('Pairing mode set to: $active');
  }

  Future<void> _initDeviceIdentity() async {
    final deviceInfo = DeviceInfoPlugin();
    try {
      if (kIsWeb) {
        final webBrowserInfo = await deviceInfo.webBrowserInfo;
        _ourDeviceId = webBrowserInfo.vendor ?? 'web-id';
      } else if (Platform.isAndroid) {
        final android = await deviceInfo.androidInfo;
        _ourDeviceId = android.id.isNotEmpty ? android.id : '${android.brand}-${android.model}';
      } else {
        _ourDeviceId = Platform.localHostname;
      }
    } catch (_) {
      _ourDeviceId = 'unknown-device';
    }
  }

  Future<void> _startServer() async {
    if (kIsWeb) return; // Web cannot bind to a local port

    try {
      _server = await HttpServer.bind(InternetAddress.anyIPv4, 8765, shared: true);
      debugPrint('WebSocketServer listening on ws://0.0.0.0:8765');

      _server!.listen((HttpRequest request) async {
        if (request.uri.path.startsWith('/ws/')) {
          final remoteDeviceId = request.uri.pathSegments.last;
          
          if (WebSocketTransformer.isUpgradeRequest(request)) {
            try {
              final socket = await WebSocketTransformer.upgrade(request);
              final channel = IOWebSocketChannel(socket);
              
              debugPrint('Incoming WebSocket connection from $remoteDeviceId');
              webSocketService.acceptConnection(channel, remoteDeviceId);
            } catch (e) {
              debugPrint('Failed to upgrade to WebSocket: $e');
            }
          } else {
            request.response
              ..statusCode = HttpStatus.badRequest
              ..write('Upgrade to WebSocket required')
              ..close();
          }
        } else {
          request.response
            ..statusCode = HttpStatus.notFound
            ..close();
        }
      });
    } catch (e) {
      debugPrint('Error starting WebSocket server: $e');
    }
  }

  void _listenForPairingRequests() {
    _messageSubscription = webSocketService.messages.listen((message) async {
      if (message is PairRequestMessage) {
        debugPrint('Received PairRequestMessage from ${message.deviceName}');
        
        try {
          // Verify trust or check if pairing mode is open
          final isTrustedDevice = await trustStore.isTrusted(message.deviceId, message.publicKeyPem);
          
          if (!isTrustedDevice && !isPairingModeActive) {
            debugPrint('Rejected unauthorized connection from ${message.deviceId}. Pairing mode is OFF.');
            await webSocketService.send(DisconnectMessage(
              deviceId: _ourDeviceId,
              timestamp: DateTime.now().millisecondsSinceEpoch,
              reason: 'unauthorized',
            ));
            await webSocketService.disconnect();
            return;
          }

          final keypair = await cryptoService.generateKeypair();
          final ourPublicKeyPem = keypair['publicKeyPem']!;
          final ourPrivateKeyPem = keypair['privateKeyPem']!;
          
          // Respond with confirmation in plaintext FIRST
          final pairConfirm = PairConfirmMessage(
            deviceId: _ourDeviceId,
            timestamp: DateTime.now().millisecondsSinceEpoch,
            serverPublicKeyPem: ourPublicKeyPem,
            accepted: true,
          );
          await webSocketService.send(pairConfirm);
          debugPrint('Sent PairConfirmMessage to ${message.deviceName}');
          
          // Establish the secure session key
          final sessionKey = await cryptoService.deriveSessionKey(
            ourPrivateKeyPem: ourPrivateKeyPem,
            theirPublicKeyPem: message.publicKeyPem,
          );
          webSocketService.setEncryptionKey(sessionKey);
          webSocketService.startSession(message.deviceId);
          debugPrint('Server set encryption key and started session. Pairing successful.');

          // Automatically trust this device since they initiated the scan manually
          final theirFingerprint = TrustedDevice.generateFingerprint(message.publicKeyPem);
          final trustedDevice = TrustedDevice(
            id: message.deviceId,
            name: message.deviceName,
            publicKeyPem: message.publicKeyPem,
            fingerprint: theirFingerprint,
            pairedAt: DateTime.now(),
            lastSeen: DateTime.now(),
          );
          await trustStore.addDevice(trustedDevice);
        } catch (e) {
          debugPrint('Failed to handle pairing request: $e');
        }
      }
    });
  }

  void dispose() {
    _messageSubscription?.cancel();
    _server?.close(force: true);
  }
}

final websocketServerServiceProvider = Provider<WebSocketServerService>((ref) {
  final ws = ref.watch(websocketServiceProvider);
  
  final service = WebSocketServerService(
    cryptoService: CryptoService(),
    trustStore: TrustStore(),
    webSocketService: ws,
  );
  
  ref.onDispose(() => service.dispose());
  return service;
});
