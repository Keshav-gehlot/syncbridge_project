class TrustedDevice {
  const TrustedDevice({
    required this.id,
    required this.name,
    required this.publicKey,
    required this.lastSeen,
  });

  final String id;
  final String name;
  final String publicKey;
  final DateTime lastSeen;

  TrustedDevice copyWith({
    String? id,
    String? name,
    String? publicKey,
    DateTime? lastSeen,
  }) {
    return TrustedDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      publicKey: publicKey ?? this.publicKey,
      lastSeen: lastSeen ?? this.lastSeen,
    );
  }

  factory TrustedDevice.fromJson(Map<String, dynamic> json) {
    return TrustedDevice(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Unknown Device',
      publicKey: json['publicKey'] as String? ?? '',
      lastSeen: DateTime.tryParse(json['lastSeen'] as String? ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'publicKey': publicKey,
      'lastSeen': lastSeen.toIso8601String(),
    };
  }
}
