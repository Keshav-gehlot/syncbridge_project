import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/app_notification.dart';

// ── State ──────────────────────────────────────────────────────────────────

class NotificationsNotifier extends Notifier<List<AppNotification>> {
  @override
  List<AppNotification> build() => [];

  void add(AppNotification notification) {
    state = [notification, ...state];
  }

  void remove(String key) {
    state = state.where((n) => n.key != key).toList();
  }

  void markRead(String key) {
    state = [
      for (final n in state)
        if (n.key == key) n.copyWith(isRead: true) else n,
    ];
  }

  void clearAll() => state = [];
}

// ── Provider ───────────────────────────────────────────────────────────────

final notificationsProvider =
    NotifierProvider<NotificationsNotifier, List<AppNotification>>(
  NotificationsNotifier.new,
);

/// Derived: unread count.
final unreadNotificationCountProvider = Provider<int>(
  (ref) => ref.watch(notificationsProvider).where((n) => !n.isRead).length,
);
