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

## 📜 License
Private Project - All rights reserved.
