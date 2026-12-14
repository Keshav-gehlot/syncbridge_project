# SyncBridge wire protocol (v1)

One format shared by the Flutter app (`lib/core/services/websocket_service.dart`,
`lib/core/models/message.dart`) and the desktop server (`desktop/server.py`).
Shared test vectors are in `protocol/fixtures/`. Both test suites read them:
`test/protocol_fixtures_test.dart` and `desktop/tests/test_server.py`. If you
change the format, change the fixtures, and both suites must still pass.

## Decision (2026-12-14)

Before v1 the two sides could not talk to each other: different type names
(`pairRequest` vs `pair_request`), different envelopes, different public-key PEM
encodings and different ciphertext layouts. v1 keeps the **app's** encodings,
because the app has the full message set (15 types) and runs on phones already
in use. The **server** was changed to match. The one change on the app side
replaces the untyped `{"payload": …}` envelope, sent as a binary frame, with a
typed envelope sent as a text frame. Both sides still read the old forms (see
"Compatibility").

## Transport

- WebSocket, default port 8765. The app connects to `ws://<host>:<port>/ws/<deviceId>`.
  The desktop server ignores the path.
- Every frame is a **text** frame holding one JSON object.

## Frames

A frame is one of the following:

1. **Bare message**: a message object (below), sent in the clear. Allowed only
   for `pairRequest`, `pairConfirm`, `heartbeat` and `disconnect`. Receivers
   drop or refuse any other type that arrives unencrypted
   (`WebSocketService.shouldDeliver`, server error `not_paired` / `encryption_required`).
2. **Encrypted envelope**: used for everything once a session key exists:
   ```json
   {"type": "encrypted", "deviceId": "<sender id>", "payload": "<base64 nonce>.<base64 ciphertext||tag>"}
   ```
3. **Error** (server to app only): `{"type": "error", "error": "<code>"}`. The
   app ignores these. Codes: `bad_json`, `bad_message`, `bad_pair_request`,
   `not_paired`, `encryption_required`, `decrypt_failed`.

Receivers answer in kind. A heartbeat that arrives encrypted gets an encrypted
heartbeat back.

## Messages

Every message has `type` (camelCase), `deviceId` (sender) and `timestamp`
(Unix ms). The full list and fields are in `lib/core/models/message.dart`. The
desktop server currently speaks only the following messages:

| type | fields besides type/deviceId/timestamp | direction |
|---|---|---|
| `pairRequest` | `deviceName`, `publicKeyPem`, `nonce` | app → desktop, clear |
| `pairConfirm` | `accepted` (bool), `serverPublicKeyPem` (`""` when rejected) | desktop → app, clear |
| `heartbeat` | `latencyMs` | both ways, every 15 s; 10 s timeout |
| `disconnect` | `reason` | both ways |
| `clipboardSync` | `content`, `format`, `sourceTag`, `direction` | both ways, encrypted |
| `fileTransferStart` | `fileId`, `filename`, `size`, `chunkCount`, `checksum` (SHA-256 hex of the whole file) | app → desktop, encrypted |
| `fileChunk` | `fileId`, `chunkIndex`, `data` (base64), `chunkChecksum` (SHA-256 hex of the chunk) | app → desktop, encrypted |
| `fileTransferAck` | `fileId`, `lastReceivedChunk` (`-1` = none yet) | desktop → app, encrypted |
| `fileTransferComplete` | `fileId`, `finalChecksum` | both ways, encrypted |

The desktop server answers any other encrypted message with a `clipboardSync`
echo. This is a test stub, and real handlers are later queue items.

## Reliability (desktop server, 2026-12-15)

- **Idle timeout.** A connection that sends nothing for 25 s (15 s heartbeat
  interval plus the 10 s timeout) is closed with code 1001.
- **Reconnect.** A device that pairs again with the same `deviceId` and the
  same public key is trusted without asking the operator again; a different key
  for a known `deviceId` is asked about like a new device. The trust store is
  still in memory only (queue task 5).
- **Files.** Chunks must arrive in order, each at most 1 MiB decoded, with a
  matching `chunkChecksum`. Every `fileTransferStart` and `fileChunk` is
  answered with `fileTransferAck` carrying the last contiguous chunk held: a
  duplicate or out-of-order chunk changes nothing and tells the sender where
  to continue. After a dropped connection, the sender repeats
  `fileTransferStart` with the same `fileId`, `size`, `chunkCount` and
  `checksum`, and continues after `lastReceivedChunk`. Resume state lives in
  the server process: a server restart starts the file again. On
  `fileTransferComplete` the whole file is checked against `checksum` and
  `finalChecksum`; on a mismatch the partial data is deleted and the server
  replies `{"type": "error", "error": "file_checksum", "fileId": …}`. Other
  errors: `bad_file_start` (missing fields, over 2 GiB, or `chunkCount`
  inconsistent with `size`), `unknown_file`, `bad_chunk`, `chunk_checksum`.
  Only the last path component of `filename` is used, with unsafe characters
  replaced; an existing name gets a ` (n)` suffix.
- **Clipboard conflicts.** Last writer wins by the sender's `timestamp`; equal
  timestamps go to the larger `deviceId`, so every side settles on the same
  value. The server answers each `clipboardSync` with the value that won.
  Sender clocks are trusted.

Tests: `desktop/tests/test_reliability.py`. The Flutter app's side of resume
(acting on `fileTransferAck`) is queue task 8.

## Keys and encryption

- **Curve**: P-256 (secp256r1).
- **Public key on the wire**: a PEM block labelled `PUBLIC KEY` whose base64
  body is the **65-byte uncompressed point** `0x04 || X || Y`. This is *not*
  SubjectPublicKeyInfo DER, despite the label. The server also accepts SPKI
  from older clients.
- **Session key**: ECDH shared secret (X coordinate, 32 bytes), then
  HKDF-SHA256 with no salt (equivalently 32 zero bytes), empty info, and 32
  bytes of output.
- **Cipher**: AES-256-GCM, 12-byte random nonce, 128-bit tag, no AAD.
  `payload` = `base64(nonce) + "." + base64(ciphertext || tag)`, standard
  base64 with padding.
- The inner plaintext is the UTF-8 JSON of one message.

## Pairing

1. The app sends a clear `pairRequest` with its public key.
2. The desktop asks its operator (`--auto-accept` skips the prompt; use it
   only for testing) and replies with a clear `pairConfirm`.
3. If `accepted` is true, both sides derive the session key and switch to
   encrypted envelopes.

The trust store and server key are still in memory only (queue item 5).

## Compatibility

- The server accepts binary frames (UTF-8 JSON) and SPKI public keys from app
  builds made before v1.
- The app reads the old untyped `{"payload": "…"}` envelope.
- Unknown message types are ignored, not treated as a broken connection. This
  lets newer peers add types.

## Regenerating the crypto vectors

`python protocol/make_fixtures.py` from the repo root rewrites
`protocol/fixtures/crypto_vectors.json`. The keys come from fixed public
labels and serve only as test vectors.
