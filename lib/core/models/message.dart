/// Base sealed class for all SyncBridge message types.
sealed class SyncMessage {
  const SyncMessage({
    required this.deviceId,
    required this.timestamp,
  });

  String get type;
  final String deviceId;
  final int timestamp; // Unix milliseconds

  Map<String, dynamic> toJson();

  /// Factory constructor that dispatches to the correct subclass based on type.
  factory SyncMessage.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String?;

    switch (type) {
      case 'pairRequest':
        return PairRequestMessage.fromJson(json);
      case 'pairConfirm':
        return PairConfirmMessage.fromJson(json);
      case 'clipboardSync':
        return ClipboardSyncMessage.fromJson(json);
      case 'notificationPush':
        return NotificationPushMessage.fromJson(json);
      case 'notificationRemoved':
        return NotificationRemovedMessage.fromJson(json);
      case 'notificationAction':
        return NotificationActionMessage.fromJson(json);
      case 'desktopNotification':
        return DesktopNotificationMessage.fromJson(json);
      case 'fileTransferStart':
        return FileTransferStartMessage.fromJson(json);
      case 'fileChunk':
        return FileChunkMessage.fromJson(json);
      case 'fileTransferComplete':
        return FileTransferCompleteMessage.fromJson(json);
      case 'fileTransferAck':
        return FileTransferAckMessage.fromJson(json);
      case 'remoteCommand':
        return RemoteCommandMessage.fromJson(json);
      case 'remoteCommandResult':
        return RemoteCommandResultMessage.fromJson(json);
      case 'heartbeat':
        return HeartbeatMessage.fromJson(json);
      case 'disconnect':
        return DisconnectMessage.fromJson(json);
      default:
        throw ArgumentError('Unknown message type: $type');
    }
  }
}

/// Pairing request from a device.
final class PairRequestMessage extends SyncMessage {
  const PairRequestMessage({
    required super.deviceId,
    required super.timestamp,
    required this.deviceName,
    required this.publicKeyPem,
    required this.nonce,
  });

  @override
  final String type = 'pairRequest';
  final String deviceName;
  final String publicKeyPem;
  final String nonce;

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'deviceId': deviceId,
      'timestamp': timestamp,
      'deviceName': deviceName,
      'publicKeyPem': publicKeyPem,
      'nonce': nonce,
    };
  }

  factory PairRequestMessage.fromJson(Map<String, dynamic> json) {
    return PairRequestMessage(
      deviceId: json['deviceId'] as String? ?? '',
      timestamp: json['timestamp'] as int? ?? 0,
      deviceName: json['deviceName'] as String? ?? '',
      publicKeyPem: json['publicKeyPem'] as String? ?? '',
      nonce: json['nonce'] as String? ?? '',
    );
  }
}

/// Pairing confirmation response.
final class PairConfirmMessage extends SyncMessage {
  const PairConfirmMessage({
    required super.deviceId,
    required super.timestamp,
    required this.accepted,
    required this.serverPublicKeyPem,
  });

  @override
  final String type = 'pairConfirm';
  final bool accepted;
  final String serverPublicKeyPem;

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'deviceId': deviceId,
      'timestamp': timestamp,
      'accepted': accepted,
      'serverPublicKeyPem': serverPublicKeyPem,
    };
  }

  factory PairConfirmMessage.fromJson(Map<String, dynamic> json) {
    return PairConfirmMessage(
      deviceId: json['deviceId'] as String? ?? '',
      timestamp: json['timestamp'] as int? ?? 0,
      accepted: json['accepted'] as bool? ?? false,
      serverPublicKeyPem: json['serverPublicKeyPem'] as String? ?? '',
    );
  }
}

/// Clipboard content synchronization.
final class ClipboardSyncMessage extends SyncMessage {
  const ClipboardSyncMessage({
    required super.deviceId,
    required super.timestamp,
    required this.content,
    required this.format,
    required this.sourceTag,
    required this.direction,
  });

  @override
  final String type = 'clipboardSync';
  final String content;
  final String format; // e.g., "text/plain", "text/html"
  final String sourceTag; // Identifier for clipboard source
  final String direction; // "android_to_desktop" or "desktop_to_android"

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'deviceId': deviceId,
      'timestamp': timestamp,
      'content': content,
      'format': format,
      'sourceTag': sourceTag,
      'direction': direction,
    };
  }

  factory ClipboardSyncMessage.fromJson(Map<String, dynamic> json) {
    return ClipboardSyncMessage(
      deviceId: json['deviceId'] as String? ?? '',
      timestamp: json['timestamp'] as int? ?? 0,
      content: json['content'] as String? ?? '',
      format: json['format'] as String? ?? 'text/plain',
      sourceTag: json['sourceTag'] as String? ?? '',
      direction: json['direction'] as String? ?? 'android_to_desktop',
    );
  }
}

/// Notification pushed from device to desktop.
final class NotificationPushMessage extends SyncMessage {
  const NotificationPushMessage({
    required super.deviceId,
    required super.timestamp,
    required this.appName,
    required this.title,
    required this.content,
    required this.actions,
    required this.notificationKey,
  });

  @override
  final String type = 'notificationPush';
  final String appName;
  final String title;
  final String content;
  final List<String> actions; // Available action labels
  final String notificationKey; // Unique identifier for this notification

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'deviceId': deviceId,
      'timestamp': timestamp,
      'appName': appName,
      'title': title,
      'content': content,
      'actions': actions,
      'notificationKey': notificationKey,
    };
  }

  factory NotificationPushMessage.fromJson(Map<String, dynamic> json) {
    final actionsList = json['actions'] as List?;
    return NotificationPushMessage(
      deviceId: json['deviceId'] as String? ?? '',
      timestamp: json['timestamp'] as int? ?? 0,
      appName: json['appName'] as String? ?? '',
      title: json['title'] as String? ?? '',
      content: json['content'] as String? ?? '',
      actions: actionsList?.cast<String>() ?? <String>[],
      notificationKey: json['notificationKey'] as String? ?? '',
    );
  }
}

/// Notification removed/dismissed on device.
final class NotificationRemovedMessage extends SyncMessage {
  const NotificationRemovedMessage({
    required super.deviceId,
    required super.timestamp,
    required this.notificationKey,
  });

  @override
  final String type = 'notificationRemoved';
  final String notificationKey;

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'deviceId': deviceId,
      'timestamp': timestamp,
      'notificationKey': notificationKey,
    };
  }

  factory NotificationRemovedMessage.fromJson(Map<String, dynamic> json) {
    return NotificationRemovedMessage(
      deviceId: json['deviceId'] as String? ?? '',
      timestamp: json['timestamp'] as int? ?? 0,
      notificationKey: json['notificationKey'] as String? ?? '',
    );
  }
}

/// Action triggered on a notification.
final class NotificationActionMessage extends SyncMessage {
  const NotificationActionMessage({
    required super.deviceId,
    required super.timestamp,
    required this.notificationId,
    required this.actionType,
    required this.actionLabel,
    required this.replyText,
  });

  @override
  final String type = 'notificationAction';
  final String notificationId;
  final String actionType; // e.g., "default", "inline_reply"
  final String actionLabel;
  final String replyText; // Empty if not an inline reply

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'deviceId': deviceId,
      'timestamp': timestamp,
      'notificationId': notificationId,
      'actionType': actionType,
      'actionLabel': actionLabel,
      'replyText': replyText,
    };
  }

  factory NotificationActionMessage.fromJson(Map<String, dynamic> json) {
    return NotificationActionMessage(
      deviceId: json['deviceId'] as String? ?? '',
      timestamp: json['timestamp'] as int? ?? 0,
      notificationId: json['notificationId'] as String? ?? '',
      actionType: json['actionType'] as String? ?? 'default',
      actionLabel: json['actionLabel'] as String? ?? '',
      replyText: json['replyText'] as String? ?? '',
    );
  }
}

/// Notification to be shown on desktop from device.
final class DesktopNotificationMessage extends SyncMessage {
  const DesktopNotificationMessage({
    required super.deviceId,
    required super.timestamp,
    required this.appName,
    required this.title,
    required this.content,
    required this.notificationId,
  });

  @override
  final String type = 'desktopNotification';
  final String appName;
  final String title;
  final String content;
  final String notificationId; // For tracking and replying

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'deviceId': deviceId,
      'timestamp': timestamp,
      'appName': appName,
      'title': title,
      'content': content,
      'notificationId': notificationId,
    };
  }

  factory DesktopNotificationMessage.fromJson(Map<String, dynamic> json) {
    return DesktopNotificationMessage(
      deviceId: json['deviceId'] as String? ?? '',
      timestamp: json['timestamp'] as int? ?? 0,
      appName: json['appName'] as String? ?? '',
      title: json['title'] as String? ?? '',
      content: json['content'] as String? ?? '',
      notificationId: json['notificationId'] as String? ?? '',
    );
  }
}

/// File transfer initiation.
final class FileTransferStartMessage extends SyncMessage {
  const FileTransferStartMessage({
    required super.deviceId,
    required super.timestamp,
    required this.fileId,
    required this.filename,
    required this.size,
    required this.chunkCount,
    required this.checksum,
  });

  @override
  final String type = 'fileTransferStart';
  final String fileId;
  final String filename;
  final int size; // Bytes
  final int chunkCount;
  final String checksum; // SHA-256 of full file

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'deviceId': deviceId,
      'timestamp': timestamp,
      'fileId': fileId,
      'filename': filename,
      'size': size,
      'chunkCount': chunkCount,
      'checksum': checksum,
    };
  }

  factory FileTransferStartMessage.fromJson(Map<String, dynamic> json) {
    return FileTransferStartMessage(
      deviceId: json['deviceId'] as String? ?? '',
      timestamp: json['timestamp'] as int? ?? 0,
      fileId: json['fileId'] as String? ?? '',
      filename: json['filename'] as String? ?? '',
      size: json['size'] as int? ?? 0,
      chunkCount: json['chunkCount'] as int? ?? 0,
      checksum: json['checksum'] as String? ?? '',
    );
  }
}

/// Single chunk of file data.
final class FileChunkMessage extends SyncMessage {
  const FileChunkMessage({
    required super.deviceId,
    required super.timestamp,
    required this.fileId,
    required this.chunkIndex,
    required this.data,
    required this.chunkChecksum,
  });

  @override
  final String type = 'fileChunk';
  final String fileId;
  final int chunkIndex;
  final String data; // Base64-encoded chunk data
  final String chunkChecksum; // SHA-256 of this chunk

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'deviceId': deviceId,
      'timestamp': timestamp,
      'fileId': fileId,
      'chunkIndex': chunkIndex,
      'data': data,
      'chunkChecksum': chunkChecksum,
    };
  }

  factory FileChunkMessage.fromJson(Map<String, dynamic> json) {
    return FileChunkMessage(
      deviceId: json['deviceId'] as String? ?? '',
      timestamp: json['timestamp'] as int? ?? 0,
      fileId: json['fileId'] as String? ?? '',
      chunkIndex: json['chunkIndex'] as int? ?? 0,
      data: json['data'] as String? ?? '',
      chunkChecksum: json['chunkChecksum'] as String? ?? '',
    );
  }
}

/// File transfer completion signal.
final class FileTransferCompleteMessage extends SyncMessage {
  const FileTransferCompleteMessage({
    required super.deviceId,
    required super.timestamp,
    required this.fileId,
    required this.finalChecksum,
  });

  @override
  final String type = 'fileTransferComplete';
  final String fileId;
  final String finalChecksum; // SHA-256 of complete file

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'deviceId': deviceId,
      'timestamp': timestamp,
      'fileId': fileId,
      'finalChecksum': finalChecksum,
    };
  }

  factory FileTransferCompleteMessage.fromJson(Map<String, dynamic> json) {
    return FileTransferCompleteMessage(
      deviceId: json['deviceId'] as String? ?? '',
      timestamp: json['timestamp'] as int? ?? 0,
      fileId: json['fileId'] as String? ?? '',
      finalChecksum: json['finalChecksum'] as String? ?? '',
    );
  }
}

/// Acknowledgment of received chunks.
final class FileTransferAckMessage extends SyncMessage {
  const FileTransferAckMessage({
    required super.deviceId,
    required super.timestamp,
    required this.fileId,
    required this.lastReceivedChunk,
  });

  @override
  final String type = 'fileTransferAck';
  final String fileId;
  final int lastReceivedChunk; // Index of last successfully received chunk

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'deviceId': deviceId,
      'timestamp': timestamp,
      'fileId': fileId,
      'lastReceivedChunk': lastReceivedChunk,
    };
  }

  factory FileTransferAckMessage.fromJson(Map<String, dynamic> json) {
    return FileTransferAckMessage(
      deviceId: json['deviceId'] as String? ?? '',
      timestamp: json['timestamp'] as int? ?? 0,
      fileId: json['fileId'] as String? ?? '',
      lastReceivedChunk: json['lastReceivedChunk'] as int? ?? 0,
    );
  }
}

/// Remote command to execute.
final class RemoteCommandMessage extends SyncMessage {
  const RemoteCommandMessage({
    required super.deviceId,
    required super.timestamp,
    required this.commandType,
    required this.params,
    required this.requestId,
  });

  @override
  final String type = 'remoteCommand';
  final String commandType; // e.g., "lock", "screenshot", "getInfo"
  final Map<String, dynamic> params;
  final String requestId; // For correlating responses

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'deviceId': deviceId,
      'timestamp': timestamp,
      'commandType': commandType,
      'params': params,
      'requestId': requestId,
    };
  }

  factory RemoteCommandMessage.fromJson(Map<String, dynamic> json) {
    final paramMap = json['params'] as Map?;
    return RemoteCommandMessage(
      deviceId: json['deviceId'] as String? ?? '',
      timestamp: json['timestamp'] as int? ?? 0,
      commandType: json['commandType'] as String? ?? '',
      params: paramMap?.cast<String, dynamic>() ?? <String, dynamic>{},
      requestId: json['requestId'] as String? ?? '',
    );
  }
}

/// Result of a remote command execution.
final class RemoteCommandResultMessage extends SyncMessage {
  const RemoteCommandResultMessage({
    required super.deviceId,
    required super.timestamp,
    required this.requestId,
    required this.success,
    required this.result,
    required this.errorMessage,
  });

  @override
  final String type = 'remoteCommandResult';
  final String requestId;
  final bool success;
  final Map<String, dynamic> result; // Command-specific output
  final String errorMessage; // Empty if success=true

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'deviceId': deviceId,
      'timestamp': timestamp,
      'requestId': requestId,
      'success': success,
      'result': result,
      'errorMessage': errorMessage,
    };
  }

  factory RemoteCommandResultMessage.fromJson(Map<String, dynamic> json) {
    final resultMap = json['result'] as Map?;
    return RemoteCommandResultMessage(
      deviceId: json['deviceId'] as String? ?? '',
      timestamp: json['timestamp'] as int? ?? 0,
      requestId: json['requestId'] as String? ?? '',
      success: json['success'] as bool? ?? false,
      result: resultMap?.cast<String, dynamic>() ?? <String, dynamic>{},
      errorMessage: json['errorMessage'] as String? ?? '',
    );
  }
}

/// Heartbeat to maintain connection and measure latency.
final class HeartbeatMessage extends SyncMessage {
  const HeartbeatMessage({
    required super.deviceId,
    required super.timestamp,
    required this.latencyMs,
  });

  @override
  final String type = 'heartbeat';
  final int latencyMs; // Measured round-trip latency

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'deviceId': deviceId,
      'timestamp': timestamp,
      'latencyMs': latencyMs,
    };
  }

  factory HeartbeatMessage.fromJson(Map<String, dynamic> json) {
    return HeartbeatMessage(
      deviceId: json['deviceId'] as String? ?? '',
      timestamp: json['timestamp'] as int? ?? 0,
      latencyMs: json['latencyMs'] as int? ?? 0,
    );
  }
}

/// Disconnection signal with optional reason.
final class DisconnectMessage extends SyncMessage {
  const DisconnectMessage({
    required super.deviceId,
    required super.timestamp,
    required this.reason,
  });

  @override
  final String type = 'disconnect';
  final String reason; // e.g., "user_initiated", "timeout", "security_violation"

  @override
  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'deviceId': deviceId,
      'timestamp': timestamp,
      'reason': reason,
    };
  }

  factory DisconnectMessage.fromJson(Map<String, dynamic> json) {
    return DisconnectMessage(
      deviceId: json['deviceId'] as String? ?? '',
      timestamp: json['timestamp'] as int? ?? 0,
      reason: json['reason'] as String? ?? 'unknown',
    );
  }
}
