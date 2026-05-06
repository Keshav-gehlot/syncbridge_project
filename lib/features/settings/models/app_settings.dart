/// All user-configurable settings for the app.
class AppSettings {
  const AppSettings({
    this.desktopHost = '',
    this.desktopPort = 8765,
    this.autoReconnect = true,
    this.clipboardSyncEnabled = true,
    this.notificationMirrorEnabled = true,
    this.showTransferNotifications = true,
    this.downloadPathOverride,
  });

  final String desktopHost;
  final int desktopPort;
  final bool autoReconnect;
  final bool clipboardSyncEnabled;
  final bool notificationMirrorEnabled;
  final bool showTransferNotifications;
  final String? downloadPathOverride;

  AppSettings copyWith({
    String? desktopHost,
    int? desktopPort,
    bool? autoReconnect,
    bool? clipboardSyncEnabled,
    bool? notificationMirrorEnabled,
    bool? showTransferNotifications,
    String? downloadPathOverride,
    bool clearDownloadPath = false,
  }) {
    return AppSettings(
      desktopHost: desktopHost ?? this.desktopHost,
      desktopPort: desktopPort ?? this.desktopPort,
      autoReconnect: autoReconnect ?? this.autoReconnect,
      clipboardSyncEnabled: clipboardSyncEnabled ?? this.clipboardSyncEnabled,
      notificationMirrorEnabled:
          notificationMirrorEnabled ?? this.notificationMirrorEnabled,
      showTransferNotifications:
          showTransferNotifications ?? this.showTransferNotifications,
      downloadPathOverride:
          clearDownloadPath ? null : (downloadPathOverride ?? this.downloadPathOverride),
    );
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      desktopHost: json['desktopHost'] as String? ?? '',
      desktopPort: json['desktopPort'] as int? ?? 8765,
      autoReconnect: json['autoReconnect'] as bool? ?? true,
      clipboardSyncEnabled: json['clipboardSyncEnabled'] as bool? ?? true,
      notificationMirrorEnabled:
          json['notificationMirrorEnabled'] as bool? ?? true,
      showTransferNotifications:
          json['showTransferNotifications'] as bool? ?? true,
      downloadPathOverride: json['downloadPathOverride'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'desktopHost': desktopHost,
      'desktopPort': desktopPort,
      'autoReconnect': autoReconnect,
      'clipboardSyncEnabled': clipboardSyncEnabled,
      'notificationMirrorEnabled': notificationMirrorEnabled,
      'showTransferNotifications': showTransferNotifications,
      if (downloadPathOverride != null)
        'downloadPathOverride': downloadPathOverride,
    };
  }
}
