# AUTOPILOT — SyncBridge
## Queue
- [x] 1. Desktop server: fix the handler for current `websockets` (it dropped every connection with error 1011), validate input instead of crashing, ask before trusting a new device (`--auto-accept` for testing), pin dependencies, add end-to-end tests and CI.
- [ ] 2. Align the wire protocol between the Flutter app and the desktop server: the app uses camelCase types (`pairRequest`, `pairConfirm`, `heartbeat`) and an untyped `{"payload": …}` envelope sent as UTF-8 bytes; the server uses snake_case and `{"type": "encrypted_payload", …}`. Write docs/PROTOCOL.md, pick one format, add shared JSON fixtures tested on both sides.
- [ ] 3. Flutter CI: `flutter analyze` and `flutter test` in GitHub Actions (Flutter isn't available in the build container, so verify on the first CI run).
- [ ] 4. Reliability tests: reconnect after drop, heartbeat timeout, large file transfer in chunks, interrupted transfer, clipboard conflict (both sides change at once).
- [ ] 5. Persist the desktop server identity key and trust store (today both reset on restart), with a pairing code shown on both screens.
- [ ] 6. Package the desktop app (Flutter desktop for Windows and Linux in CI).
- [ ] 7. BLOCKED: needs Keshav – real Android phones (Vivo/OnePlus) — background-survival and OEM keepalive checks.
## Run log
- 2026-12-06 (IST) · app · desktop server handler fix + input validation + pairing approval + 8 end-to-end tests + CI · 94b61eb (main) · tests: pass (8/8; all 8 fail on the old server) · skills: engineering:testing-strategy, anthropic-skills:ponytail · next: 2 · blockers: real phones for OEM checks
