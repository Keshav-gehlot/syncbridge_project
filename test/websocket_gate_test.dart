import 'package:flutter_test/flutter_test.dart';
import 'package:syncbridge/core/models/message.dart';
import 'package:syncbridge/core/services/websocket_service.dart';

void main() {
  const clip = ClipboardSyncMessage(
    deviceId: 'intruder',
    timestamp: 0,
    content: 'pwned',
    format: 'text/plain',
    sourceTag: 'x',
    direction: 'desktop_to_android',
  );
  const beat = HeartbeatMessage(deviceId: 'd', timestamp: 0, latencyMs: 1);
  const bye = DisconnectMessage(deviceId: 'd', timestamp: 0, reason: 'r');

  test('app messages need the paired session (encryption)', () {
    expect(WebSocketService.shouldDeliver(clip, encrypted: false), isFalse);
    expect(WebSocketService.shouldDeliver(clip, encrypted: true), isTrue);
  });

  test('handshake and keepalive may arrive before pairing', () {
    expect(WebSocketService.shouldDeliver(beat, encrypted: false), isTrue);
    expect(WebSocketService.shouldDeliver(bye, encrypted: false), isTrue);
  });
}
