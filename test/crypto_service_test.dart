import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:syncbridge/core/services/crypto_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CryptoService Math Round-trip Tests', () {
    late CryptoService alice;
    late CryptoService bob;

    setUp(() {
      // Use standard default mock for secure storage to prevent MissingPluginException
      FlutterSecureStorage.setMockInitialValues({});
      alice = CryptoService();
      bob = CryptoService();
    });

    test('Full handshake and AES-GCM encryption roundtrip', () async {
      // 1. Alice generates keypair
      final aliceKeys = await alice.generateKeypair();
      expect(aliceKeys['privateKeyPem'], isNotEmpty);
      expect(aliceKeys['publicKeyPem'], isNotEmpty);

      // 2. Bob generates keypair
      final bobKeys = await bob.generateKeypair();
      expect(bobKeys['privateKeyPem'], isNotEmpty);
      expect(bobKeys['publicKeyPem'], isNotEmpty);

      // 3. Derive session keys
      final aliceSessionKey = await alice.deriveSessionKey(
        ourPrivateKeyPem: aliceKeys['privateKeyPem']!,
        theirPublicKeyPem: bobKeys['publicKeyPem']!,
      );

      final bobSessionKey = await bob.deriveSessionKey(
        ourPrivateKeyPem: bobKeys['privateKeyPem']!,
        theirPublicKeyPem: aliceKeys['publicKeyPem']!,
      );

      // 4. Validate ECDH + HKDF result (both sides must compute identical keys)
      expect(aliceSessionKey, equals(bobSessionKey));
      expect(aliceSessionKey.length, 32, reason: 'AES-256 requires 32-byte key');

      // 5. Encrypt data from Alice
      final plaintext = utf8.encode('Hello Bob, this is a top secret message.');
      final payload = alice.encrypt(Uint8List.fromList(plaintext), aliceSessionKey);

      expect(payload.ciphertext, isNotEmpty);
      expect(payload.nonce.length, 12, reason: 'GCM nonce must be 12 bytes');
      expect(payload.tag.length, 16, reason: 'GCM tag must be 16 bytes');

      // 6. Decrypt data by Bob
      final decrypted = bob.decrypt(payload, bobSessionKey);
      
      expect(utf8.decode(decrypted), 'Hello Bob, this is a top secret message.');
    });

    test('Invalid MAC detection', () async {
      final aliceKeys = await alice.generateKeypair();
      final bobKeys = await bob.generateKeypair();

      final aliceSessionKey = await alice.deriveSessionKey(
        ourPrivateKeyPem: aliceKeys['privateKeyPem']!,
        theirPublicKeyPem: bobKeys['publicKeyPem']!,
      );

      final payload = alice.encrypt(Uint8List.fromList(utf8.encode('Data')), aliceSessionKey);

      // Tamper with the ciphertext
      final tamperedCiphertext = Uint8List.fromList(payload.ciphertext);
      tamperedCiphertext[0] ^= 0xFF; // flip bits

      final tamperedPayload = EncryptedPayload(
        ciphertext: tamperedCiphertext,
        nonce: payload.nonce,
        tag: payload.tag,
      );

      // Bob tries to decrypt tampered data
      expect(
        () => bob.decrypt(tamperedPayload, aliceSessionKey),
        throwsA(isA<InvalidMacException>()),
      );
    });
    
    test('Base64 WebSocket Wrapper Test', () async {
      final keys = await alice.generateKeypair();
      final sessionKey = await alice.deriveSessionKey(
        ourPrivateKeyPem: keys['privateKeyPem']!,
        theirPublicKeyPem: keys['publicKeyPem']!, // derive against self for simple test
      );
      
      final message = '{"type":"clipboard","content":"test"}';
      final b64 = alice.encryptToBase64(plaintext: message, key: sessionKey);
      
      expect(b64.split('.').length, 2, reason: 'Should be nonce.ciphertext_with_tag');
      
      final decrypted = alice.decryptFromBase64(encrypted: b64, key: sessionKey);
      expect(decrypted, message);
    });
  });
}
