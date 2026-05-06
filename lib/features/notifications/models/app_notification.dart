/// A single mirrored Android notification stored in the app.
class AppNotification {
  const AppNotification({
    required this.key,
    required this.appName,
    required this.title,
    required this.content,
    required this.receivedAt,
    this.actions = const [],
    this.isRead = false,
  });

  final String key;
  final String appName;
  final String title;
  final String content;
  final DateTime receivedAt;
  final List<String> actions;
  final bool isRead;

  AppNotification copyWith({
    bool? isRead,
  }) {
    return AppNotification(
      key: key,
      appName: appName,
      title: title,
      content: content,
      receivedAt: receivedAt,
      actions: actions,
      isRead: isRead ?? this.isRead,
    );
  }

  @override
  String toString() =>
      'AppNotification(key: $key, appName: $appName, title: $title)';
}
