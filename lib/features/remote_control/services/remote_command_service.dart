import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/message.dart';
import '../../../core/providers/connection_provider.dart';
import '../models/remote_command.dart';
import '../providers/remote_control_provider.dart';

// ── Channel ────────────────────────────────────────────────────────────────

const _kChannel = MethodChannel('syncbridge/remote_command');
const _uuid = Uuid();

// ── Service ────────────────────────────────────────────────────────────────

/// Routes remote command results from the WS stream back to the Riverpod notifier,
/// and dispatches local executions to the native MethodChannel.
class RemoteCommandService {
  RemoteCommandService(this._ref) {
    _initWsListener();
  }

  final Ref _ref;
  StreamSubscription? _wsSub;

  // ── Local execution (this device executes a command) ──────────────────

  Future<Map<String, dynamic>> executeLocally(RemoteCommandType type,
      {Map<String, dynamic> params = const {}}) async {
    final method = _methodName(type);
    try {
      final result =
          await _kChannel.invokeMapMethod<String, dynamic>(method, params);
      return result ?? {};
    } on PlatformException catch (e) {
      throw RemoteCommandException(e.code, e.message ?? 'Unknown error');
    }
  }

  // ── Remote dispatch (send command over WS) ────────────────────────────

  Future<RemoteCommandResult> sendRemote(
    RemoteCommandType type, {
    Map<String, dynamic> params = const {},
    String? targetDeviceId,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final requestId = _uuid.v4();
    final ws = _ref.read(websocketServiceProvider);

    final msg = RemoteCommandMessage(
      deviceId: 'android_client',
      timestamp: DateTime.now().millisecondsSinceEpoch,
      commandType: type.key,
      params: params,
      requestId: requestId,
    );

    await ws.send(msg, targetDeviceId: targetDeviceId);

    // Wait for the matching result with timeout
    final result = await ws.messages
        .where((m) => m is RemoteCommandResultMessage && m.requestId == requestId)
        .cast<RemoteCommandResultMessage>()
        .first
        .timeout(timeout, onTimeout: () => throw TimeoutException('Command timed out'));

    return RemoteCommandResult(
      requestId: result.requestId,
      success: result.success,
      result: result.result,
      errorMessage: result.errorMessage,
    );
  }

  void dispose() => _wsSub?.cancel();

  // ── Private ────────────────────────────────────────────────────────────

  void _initWsListener() {
    final ws = _ref.read(websocketServiceProvider);
    _wsSub = ws.messages.listen((msg) {
      if (msg is RemoteCommandResultMessage) {
        final result = RemoteCommandResult(
          requestId: msg.requestId,
          success: msg.success,
          result: msg.result,
          errorMessage: msg.errorMessage,
        );
        _ref.read(remoteControlProvider.notifier).handleResult(result);
      }
    });
  }

  String _methodName(RemoteCommandType type) {
    return switch (type) {
      RemoteCommandType.lock            => 'lock',
      RemoteCommandType.screenshot      => 'screenshot',
      RemoteCommandType.volumeUp        => 'volumeUp',
      RemoteCommandType.volumeDown      => 'volumeDown',
      RemoteCommandType.mediaPlayPause  => 'mediaPlayPause',
      RemoteCommandType.mediaNext       => 'mediaNext',
      RemoteCommandType.mediaPrev       => 'mediaPrev',
      RemoteCommandType.getDeviceInfo   => 'getDeviceInfo',
    };
  }
}

class RemoteCommandException implements Exception {
  const RemoteCommandException(this.code, this.message);
  final String code;
  final String message;
  @override
  String toString() => 'RemoteCommandException($code): $message';
}

// ── Provider ───────────────────────────────────────────────────────────────

final remoteCommandServiceProvider = Provider<RemoteCommandService>((ref) {
  final service = RemoteCommandService(ref);
  ref.onDispose(service.dispose);
  return service;
});
