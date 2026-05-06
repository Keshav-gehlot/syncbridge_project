import 'package:crypto/crypto.dart';

/// Represents a trusted paired device for secure communication
class TrustedDevice {
  final String id;
  final String name;
  final String publicKeyPem;
  final String fingerprint; // SHA-256 hash of publicKeyPem for verification
  final DateTime pairedAt;
  final DateTime lastSeen;

  TrustedDevice({
    required this.id,
    required this.name,
    required this.publicKeyPem,
    required this.fingerprint,
    required this.pairedAt,
    required this.lastSeen,
  });

  /// Generate fingerprint from public key
  static String generateFingerprint(String publicKeyPem) {
    return sha256.convert(publicKeyPem.codeUnits).toString();
  }

  /// Serialize to JSON for storage
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'publicKeyPem': publicKeyPem,
        'fingerprint': fingerprint,
        'pairedAt': pairedAt.toIso8601String(),
        'lastSeen': lastSeen.toIso8601String(),
      };

  /// Deserialize from JSON
  factory TrustedDevice.fromJson(Map<String, dynamic> json) {
    return TrustedDevice(
      id: json['id'] as String,
      name: json['name'] as String,
      publicKeyPem: json['publicKeyPem'] as String,
      fingerprint: json['fingerprint'] as String,
      pairedAt: DateTime.parse(json['pairedAt'] as String),
      lastSeen: DateTime.parse(json['lastSeen'] as String),
    );
  }

  /// Create a copy with updated fields
  TrustedDevice copyWith({
    String? id,
    String? name,
    String? publicKeyPem,
    String? fingerprint,
    DateTime? pairedAt,
    DateTime? lastSeen,
  }) {
    return TrustedDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      publicKeyPem: publicKeyPem ?? this.publicKeyPem,
      fingerprint: fingerprint ?? this.fingerprint,
      pairedAt: pairedAt ?? this.pairedAt,
      lastSeen: lastSeen ?? this.lastSeen,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrustedDevice &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          fingerprint == other.fingerprint;

  @override
  int get hashCode => id.hashCode ^ fingerprint.hashCode;
}
