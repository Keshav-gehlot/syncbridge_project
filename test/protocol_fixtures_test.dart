// Checks the app against the shared wire-protocol fixtures in protocol/fixtures/
// (docs/PROTOCOL.md). desktop/tests/test_server.py checks the same files.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:convert/convert.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncbridge/core/models/message.dart';
import 'package:syncbridge/core/services/crypto_service.dart';
import 'package:syncbridge/core/services/websocket_service.dart';

Map<String, dynamic> _load(String name) =>
    jsonDecode(File('protocol/fixtures/$name').readAsStringSync())
        as Map<String, dynamic>;

/// The app stores its private key as a PEM block around the big-endian scalar.
String _privatePem(String scalarHex) =>
    '-----BEGIN EC PRIVATE KEY-----\n'
    '${base64Encode(hex.decode(scalarHex))}\n'
    '-----END EC PRIVATE KEY-----';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messages = _load('messages.json');
  final vectors = _load('crypto_vectors.json');
  final sessionKey = Uint8List.fromList(hex.decode(vectors['sessionKeyHex'] as String));
  late CryptoService crypto;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    crypto = CryptoService();
  });

  group('message fixtures', () {
    for (final raw in messages['messages'] as List<dynamic>) {
      final json = Map<String, dynamic>.from(raw as Map);
      test('${json['type']} round-trips exactly', () {
        expect(SyncMessage.fromJson(json).toJson(), equals(json));
      });
    }
  });

  group('crypto vectors', () {
    test('app derives the same session key as the desktop server', () async {
      final key = await crypto.deriveSessionKey(
        ourPrivateKeyPem: _privatePem(vectors['clientPrivateScalarHex'] as String),
        theirPublicKeyPem: vectors['desktopPublicKeyPem'] as String,
      );
      expect(hex.encode(key), vectors['sessionKeyHex']);
    });

    test('and from the desktop side of the exchange', () async {
      final key = await crypto.deriveSessionKey(
        ourPrivateKeyPem: _privatePem(vectors['desktopPrivateScalarHex'] as String),
        theirPublicKeyPem: vectors['clientPublicKeyPem'] as String,
      );
      expect(hex.encode(key), vectors['sessionKeyHex']);
    });

    test('app decrypts a payload sealed by the desktop server', () {
      expect(
        crypto.decryptFromBase64(
          encrypted: vectors['encryptedPayload'] as String,
          key: sessionKey,
        ),
        vectors['plaintext'],
      );
    });
  });

  group('framing', () {
    String decrypt(String p) => crypto.decryptFromBase64(encrypted: p, key: sessionKey);

    test('fixture envelope decodes to the inner message, marked encrypted', () {
      final frame = WebSocketService.decodeFrame(
        jsonEncode(messages['envelope']),
        decrypt: decrypt,
      );
      expect(frame, isNotNull);
      expect(frame!.encrypted, isTrue);
      expect(frame.json, jsonDecode(vectors['plaintext'] as String));
      expect(SyncMessage.fromJson(frame.json), isA<ClipboardSyncMessage>());
    });

    test('encrypted frames use the typed envelope and round-trip', () {
      const beat = HeartbeatMessage(deviceId: 'phone-test', timestamp: 1, latencyMs: 0);
      final text = WebSocketService.encodeFrame(
        beat,
        encrypt: (p) => crypto.encryptToBase64(plaintext: p, key: sessionKey),
      );
      final env = jsonDecode(text) as Map<String, dynamic>;
      expect(env.keys.toSet(), (messages['envelope'] as Map).keys.toSet());
      expect(env['type'], 'encrypted');
      final back = WebSocketService.decodeFrame(text, decrypt: decrypt)!;
      expect(back.encrypted, isTrue);
      expect(back.json, beat.toJson());
    });

    test('without a key the bare message is sent and read as unencrypted', () {
      final pair = Map<String, dynamic>.from(
        (messages['messages'] as List).first as Map,
      );
      final text = WebSocketService.encodeFrame(SyncMessage.fromJson(pair));
      expect(jsonDecode(text), pair);
      final back = WebSocketService.decodeFrame(text)!;
      expect(back.encrypted, isFalse);
      expect(back.json, pair);
    });

    test('server error replies and unkeyed encrypted frames are ignored', () {
      expect(WebSocketService.decodeFrame('{"type":"error","error":"not_paired"}'), isNull);
      expect(WebSocketService.decodeFrame(jsonEncode(messages['envelope'])), isNull);
    });

    test('pre-v1 untyped envelope is still read', () {
      final legacy = jsonEncode({'payload': vectors['encryptedPayload']});
      final frame = WebSocketService.decodeFrame(legacy, decrypt: decrypt)!;
      expect(frame.encrypted, isTrue);
      expect(frame.json['type'], 'clipboardSync');
    });
  });
}
