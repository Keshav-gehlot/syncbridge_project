/// All supported remote command types.
enum RemoteCommandType {
  lock,
  screenshot,
  volumeUp,
  volumeDown,
  mediaPlayPause,
  mediaNext,
  mediaPrev,
  getDeviceInfo,
}

extension RemoteCommandTypeX on RemoteCommandType {
  String get key => name;

  static RemoteCommandType fromKey(String key) {
    return RemoteCommandType.values.firstWhere(
      (e) => e.name == key,
      orElse: () => RemoteCommandType.getDeviceInfo,
    );
  }
}

/// Represents a remote command request created by the user in the UI.
class RemoteCommandRequest {
  const RemoteCommandRequest({
    required this.requestId,
    required this.type,
    this.params = const {},
  });

  final String requestId;
  final RemoteCommandType type;
  final Map<String, dynamic> params;

  @override
  String toString() => 'RemoteCommandRequest($type, id: $requestId)';
}

/// Represents the result of a remote command.
class RemoteCommandResult {
  const RemoteCommandResult({
    required this.requestId,
    required this.success,
    this.result = const {},
    this.errorMessage = '',
  });

  final String requestId;
  final bool success;
  final Map<String, dynamic> result;
  final String errorMessage;

  @override
  String toString() =>
      'RemoteCommandResult(id: $requestId, success: $success)';
}
