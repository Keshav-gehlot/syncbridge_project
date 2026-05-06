import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:convert/convert.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pointycastle/export.dart';

/// Thrown when AES-GCM authentication tag verification fails.
class InvalidMacException implements Exception {
  const InvalidMacException(this.message);

  final String message;

  @override
  String toString() => 'InvalidMacException: $message';
}

class EncryptedPayload {
  const EncryptedPayload({
    required this.ciphertext,
    required this.nonce,
    required this.tag,
  });

  final Uint8List ciphertext;
  final Uint8List nonce;
  final Uint8List tag;

  Map<String, String> toJson() => {
        'ciphertext': base64Encode(ciphertext),
        'nonce': base64Encode(nonce),
        'tag': base64Encode(tag),
      };

  factory EncryptedPayload.fromJson(Map<String, dynamic> json) {
    return EncryptedPayload(
      ciphertext: Uint8List.fromList(base64Decode(json['ciphertext'] as String)),
      nonce: Uint8List.fromList(base64Decode(json['nonce'] as String)),
      tag: Uint8List.fromList(base64Decode(json['tag'] as String)),
    );
  }
}

class CryptoService {
  static const int _keyLength = 32;
  static const int _nonceLength = 12;
  static const int _tagLengthBits = 128;
  static const String _keypairStorageKey = 'syncbridge_ecc_keypair';

  final FlutterSecureStorage _storage;
  final ECDomainParameters _domainParams = ECDomainParameters('prime256v1');

  CryptoService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  /// Generates or loads persisted keypair.
  /// Returns map with `privateKeyPem` and `publicKeyPem`.
  Future<Map<String, String>> generateKeypair() async {
    final existing = await _storage.read(key: _keypairStorageKey);
    if (existing != null) {
      final decoded = jsonDecode(existing) as Map<String, dynamic>;
      return {
        'privateKeyPem': decoded['privateKeyPem'] as String,
        'publicKeyPem': decoded['publicKeyPem'] as String,
      };
    }

    final generator = ECKeyGenerator();
    final random = FortunaRandom()..seed(KeyParameter(_randomBytes(32)));
    generator.init(
      ParametersWithRandom(
        ECKeyGeneratorParameters(_domainParams),
        random,
      ),
    );

    final keyPair = generator.generateKeyPair();
    final privateKey = keyPair.privateKey as ECPrivateKey;
    final publicKey = keyPair.publicKey as ECPublicKey;

    final privateKeyPem = _encodePrivateKeyToPem(privateKey);
    final publicKeyPem = _encodePublicKeyToPem(publicKey);

    await _storage.write(
      key: _keypairStorageKey,
      value: jsonEncode({
        'privateKeyPem': privateKeyPem,
        'publicKeyPem': publicKeyPem,
      }),
    );

    return {
      'privateKeyPem': privateKeyPem,
      'publicKeyPem': publicKeyPem,
    };
  }

  Future<Uint8List> deriveSessionKey({
    required String ourPrivateKeyPem,
    required String theirPublicKeyPem,
  }) async {
    final ourPrivate = _decodePrivateKeyFromPem(ourPrivateKeyPem);
    final theirPublic = _decodePublicKeyFromPem(theirPublicKeyPem);
    final sharedSecret = _ecdhComputeSecret(ourPrivate, theirPublic);
    return _hkdfSha256(sharedSecret, _keyLength);
  }

  EncryptedPayload encrypt(Uint8List plaintext, Uint8List sessionKey) {
    _validateKey(sessionKey);

    final nonce = _randomBytes(_nonceLength);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        true,
        AEADParameters(
          KeyParameter(sessionKey),
          _tagLengthBits,
          nonce,
          Uint8List(0),
        ),
      );

    final output = Uint8List(cipher.getOutputSize(plaintext.length));
    var offset = cipher.processBytes(plaintext, 0, plaintext.length, output, 0);
    offset += cipher.doFinal(output, offset);

    final ciphertextLength = offset - 16;
    return EncryptedPayload(
      ciphertext: output.sublist(0, ciphertextLength),
      nonce: nonce,
      tag: output.sublist(ciphertextLength, offset),
    );
  }

  Uint8List decrypt(EncryptedPayload payload, Uint8List sessionKey) {
    _validateKey(sessionKey);

    final ciphertextWithTag = Uint8List(payload.ciphertext.length + payload.tag.length)
      ..setRange(0, payload.ciphertext.length, payload.ciphertext)
      ..setRange(
        payload.ciphertext.length,
        payload.ciphertext.length + payload.tag.length,
        payload.tag,
      );

    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        false,
        AEADParameters(
          KeyParameter(sessionKey),
          _tagLengthBits,
          payload.nonce,
          Uint8List(0),
        ),
      );

    try {
      final output = Uint8List(cipher.getOutputSize(ciphertextWithTag.length));
      var offset =
          cipher.processBytes(ciphertextWithTag, 0, ciphertextWithTag.length, output, 0);
      offset += cipher.doFinal(output, offset);
      return output.sublist(0, offset);
    } on InvalidCipherTextException {
      throw const InvalidMacException('Payload authentication failed.');
    }
  }

  /// Backward-compatible helper used by existing websocket framing.
  String encryptToBase64({
    required String plaintext,
    required Uint8List key,
    Uint8List? aad,
  }) {
    _validateKey(key);

    final nonce = _randomBytes(_nonceLength);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        true,
        AEADParameters(
          KeyParameter(key),
          _tagLengthBits,
          nonce,
          aad ?? Uint8List(0),
        ),
      );

    final input = Uint8List.fromList(utf8.encode(plaintext));
    final output = Uint8List(cipher.getOutputSize(input.length));
    var offset = cipher.processBytes(input, 0, input.length, output, 0);
    offset += cipher.doFinal(output, offset);

    return '${base64Encode(nonce)}.${base64Encode(output.sublist(0, offset))}';
  }

  /// Backward-compatible helper used by existing websocket framing.
  String decryptFromBase64({
    required String encrypted,
    required Uint8List key,
    Uint8List? aad,
  }) {
    _validateKey(key);

    final chunks = encrypted.split('.');
    if (chunks.length != 2) {
      throw const FormatException('Invalid encrypted payload format.');
    }

    final nonce = Uint8List.fromList(base64Decode(chunks[0]));
    final ciphertext = Uint8List.fromList(base64Decode(chunks[1]));

    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        false,
        AEADParameters(
          KeyParameter(key),
          _tagLengthBits,
          nonce,
          aad ?? Uint8List(0),
        ),
      );

    final output = Uint8List(cipher.getOutputSize(ciphertext.length));
    var offset = cipher.processBytes(ciphertext, 0, ciphertext.length, output, 0);
    offset += cipher.doFinal(output, offset);
    return utf8.decode(output.sublist(0, offset));
  }

  String _encodePrivateKeyToPem(ECPrivateKey key) {
    final bytes = _encodeInteger(key.d!);
    return _formatPem('EC PRIVATE KEY', bytes);
  }

  String _encodePublicKeyToPem(ECPublicKey key) {
    final point = key.Q!;
    final x = point.x?.toBigInteger() ?? BigInt.zero;
    final y = point.y?.toBigInteger() ?? BigInt.zero;
    final xBytes = _ensureLength(_encodeInteger(x), 32);
    final yBytes = _ensureLength(_encodeInteger(y), 32);

    final uncompressed = Uint8List(1 + xBytes.length + yBytes.length)
      ..[0] = 0x04
      ..setRange(1, 33, xBytes)
      ..setRange(33, 65, yBytes);

    return _formatPem('PUBLIC KEY', uncompressed);
  }

  ECPrivateKey _decodePrivateKeyFromPem(String pem) {
    final der = _decodePemBlock(pem);
    return ECPrivateKey(_decodeInteger(der), _domainParams);
  }

  ECPublicKey _decodePublicKeyFromPem(String pem) {
    final raw = _decodePemBlock(pem);
    if (raw.length != 65 || raw[0] != 0x04) {
      throw const FormatException('Invalid public key encoding.');
    }

    final x = _decodeInteger(raw.sublist(1, 33));
    final y = _decodeInteger(raw.sublist(33, 65));
    final point = _domainParams.curve.createPoint(x, y);
    return ECPublicKey(point, _domainParams);
  }

  Uint8List _ecdhComputeSecret(ECPrivateKey ourPrivateKey, ECPublicKey theirPublicKey) {
    final shared = theirPublicKey.Q! * ourPrivateKey.d!;
    final x = shared?.x?.toBigInteger() ?? BigInt.zero;
    return _ensureLength(_encodeInteger(x), 32);
  }

  Uint8List _hkdfSha256(Uint8List ikm, int length) {
    final extractHmac = HMac(SHA256Digest(), 64)..init(KeyParameter(Uint8List(32)));
    extractHmac.update(ikm, 0, ikm.length);
    final prk = Uint8List(32);
    extractHmac.doFinal(prk, 0);

    final okm = Uint8List(length);
    var t = Uint8List(0);
    var generated = 0;
    var counter = 1;

    while (generated < length) {
      final expandHmac = HMac(SHA256Digest(), 64)..init(KeyParameter(prk));
      if (t.isNotEmpty) {
        expandHmac.update(t, 0, t.length);
      }
      expandHmac.updateByte(counter);
      t = Uint8List(32);
      expandHmac.doFinal(t, 0);

      final remaining = length - generated;
      final copyLen = remaining > t.length ? t.length : remaining;
      okm.setRange(generated, generated + copyLen, t);
      generated += copyLen;
      counter += 1;
    }

    return okm;
  }

  Uint8List _decodePemBlock(String pem) {
    final body = pem
        .split('\n')
        .where((line) => !line.startsWith('-----') && line.trim().isNotEmpty)
        .join();
    return Uint8List.fromList(base64Decode(body));
  }

  String _formatPem(String type, Uint8List encoded) {
    final b64 = base64Encode(encoded);
    final lines = <String>[];
    for (var i = 0; i < b64.length; i += 64) {
      lines.add(b64.substring(i, (i + 64 > b64.length) ? b64.length : i + 64));
    }
    return '-----BEGIN $type-----\n${lines.join('\n')}\n-----END $type-----';
  }

  Uint8List _encodeInteger(BigInt value) {
    final encoded = value.toRadixString(16);
    final evenHex = encoded.padLeft(encoded.length + encoded.length % 2, '0');
    return Uint8List.fromList(hex.decode(evenHex));
  }

  BigInt _decodeInteger(Uint8List bytes) {
    if (bytes.isEmpty) return BigInt.zero;
    return BigInt.parse(hex.encode(bytes), radix: 16);
  }

  Uint8List _ensureLength(Uint8List bytes, int length) {
    if (bytes.length == length) return bytes;
    if (bytes.length > length) return bytes.sublist(bytes.length - length);

    final padded = Uint8List(length);
    padded.setRange(length - bytes.length, length, bytes);
    return padded;
  }

  void _validateKey(Uint8List key) {
    if (key.length != _keyLength) {
      throw ArgumentError('AES-256-GCM requires a 32-byte key.');
    }
  }

  Uint8List _randomBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(List<int>.generate(length, (_) => random.nextInt(256)));
  }
}
