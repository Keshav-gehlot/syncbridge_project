import 'dart:convert';
import 'dart:io' show Platform, NetworkInterface, InternetAddressType;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/pairing_service.dart';
import '../../../core/services/websocket_server_service.dart';

class QrDisplayScreen extends ConsumerStatefulWidget {
  const QrDisplayScreen({super.key});

  @override
  ConsumerState<QrDisplayScreen> createState() => _QrDisplayScreenState();
}

class _QrDisplayScreenState extends ConsumerState<QrDisplayScreen> {
  String? _qrPayload;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(websocketServerServiceProvider).setPairingMode(true);
    });
    _generatePayload();
  }

  @override
  void dispose() {
    ref.read(websocketServerServiceProvider).setPairingMode(false);
    super.dispose();
  }

  Future<void> _generatePayload() async {
    try {
      final cryptoService = ref.read(cryptoServiceProvider);
      // Ensure we have generated a keypair
      final keypair = await cryptoService.generateKeypair();

      final identity = await _resolveDeviceIdentity();
      final deviceId = identity.$1;
      final deviceName = identity.$2;

      final ip = await _resolveLocalIp();
      final nonce = 'manual-${DateTime.now().microsecondsSinceEpoch}';

      final payloadJson = {
        'ip': ip,
        'port': 8765,
        'name': deviceName,
        'deviceId': deviceId,
        'publicKeyPem': keypair['publicKeyPem'],
        'nonce': nonce,
      };

      final payloadString = jsonEncode(payloadJson);
      final payloadBase64 = base64Encode(utf8.encode(payloadString));

      setState(() {
        _qrPayload = payloadBase64;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Failed to generate QR: $e';
        });
      }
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

  Future<String> _resolveLocalIp() async {
    if (kIsWeb) return '127.0.0.1';
    
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
        includeLinkLocal: false,
      );
      for (final networkInterface in interfaces) {
        for (final address in networkInterface.addresses) {
          if (!address.isLoopback && address.type == InternetAddressType.IPv4) {
            return address.address;
          }
        }
      }
    } catch (_) {
      // Fall through to loopback.
    }
    return '127.0.0.1';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Show QR Code'),
        centerTitle: true,
      ),
      body: Center(
        child: _error != null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  Text(_error!),
                ],
              )
            : _qrPayload == null
                ? const CircularProgressIndicator()
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Scan this QR code from another device\nto securely pair them.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                      const SizedBox(height: 32),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 10,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: QrImageView(
                          data: _qrPayload!,
                          version: QrVersions.auto,
                          size: 250.0,
                          backgroundColor: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 32),
                      const Text(
                        'This QR Code contains your network IP\nand temporary public key.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
      ),
    );
  }
}
