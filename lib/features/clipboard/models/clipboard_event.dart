class ClipboardEvent {
  const ClipboardEvent({
    required this.content,
    required this.format,
    required this.timestamp,
    required this.sourceTag,
    required this.direction,
  });

  final String content;
  final String format;
  final int timestamp;
  final String sourceTag;
  final String direction;

  Map<String, dynamic> toJson() => {
    'content': content,
    'format': format,
    'timestamp': timestamp,
    'sourceTag': sourceTag,
    'direction': direction,
  };

  factory ClipboardEvent.fromJson(Map<String, dynamic> json) {
    return ClipboardEvent(
      content: json['content'] as String? ?? '',
      format: json['format'] as String? ?? 'text/plain',
      timestamp: json['timestamp'] as int? ?? 0,
      sourceTag: json['sourceTag'] as String? ?? '',
      direction: json['direction'] as String? ?? 'local',
    );
  }
}
