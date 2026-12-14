# SyncBridge

SyncBridge is a high-performance, secure, and cross-platform synchronization tool designed to bridge the gap between your Android devices and Desktop.

## 🚀 Key Features

- **Instant Clipboard Sync**: Real-time clipboard sharing with low latency.
- **OEM Optimized**: Deep integration for Vivo (OriginOS) and OnePlus (OxygenOS) to ensure background survival.
- **Tablet First**: Premium adaptive layout for large screens like the OnePlus Pad 3.
- **Secure by Design**: ECDH key exchange and end-to-end encrypted WebSocket communication.
- **Local Network Only**: Privacy-focused, no cloud storage or account required.

## 📱 Platform Support

- **Android**: 10.0+ (Optimized for Android 15 / OxygenOS 15)
- **Windows / macOS / Linux**: Flutter-based desktop client

## 🏗️ Technical Architecture

### Background Resilience
Modern Android systems aggressively kill background processes. SyncBridge uses a multi-layered "Keepalive" strategy:
- **`KeepaliveService` (Kotlin)**: A dedicated native service for connectivity monitoring.
- **`KeepaliveWorkerJob`**: Persistent `JobScheduler` task for reboot survival.
- **`OemCompatManager`**: Automated sequential setup flow for restricted OEM environments.

### UI / UX
- **Theme**: Premium glassmorphism-inspired design with rich dark mode support.
- **Adaptive Shell**: Split-panel layout for tablets/desktops; single-pane for mobile.
- **Animated Components**: Visual feedback for sync status and connection health.

## 🛠️ Development

### Prerequisites
- Flutter SDK (latest stable)
- Android Studio / VS Code
- Native dependencies: `device_info_plus`, `android_intent_plus`, `riverpod`

### Building
```bash
# Build release APK
flutter build apk --release

# Run debug on device
flutter run
```

### Desktop test server (`desktop/`)
A minimal Python WebSocket server for testing pairing and encrypted messages (ECDH P-256 → HKDF-SHA256 → AES-256-GCM).

```bash
cd desktop
pip install -r requirements.txt
python server.py --host 0.0.0.0 --port 8765   # asks y/N at the terminal before trusting a device
python server.py --auto-accept                 # testing only: trusts any device on the network
python server.py --receive-dir D:/Received     # where received files go (default ~/SyncBridge/Received)
pip install -r requirements-dev.txt && python -m pytest -q tests
```

Known gap: the Android app currently uses a different wire format (camelCase types such as `pairConfirm`, and an untyped `{"payload": …}` envelope), so the app and this server don't interoperate yet. See AUTOPILOT.md.

## 📜 License
Private Project - All rights reserved.
