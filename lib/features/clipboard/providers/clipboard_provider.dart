// Barrel re-export so UI can import from one place.
export 'clipboard_history_notifier.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/clipboard_event.dart';
import 'clipboard_history_notifier.dart';

/// Derived: most recent clipboard entry, or null.
final latestClipboardProvider = Provider<ClipboardEvent?>((ref) {
  final history = ref.watch(clipboardHistoryProvider);
  return history.isNotEmpty ? history.first : null;
});

/// Derived: total number of items in the clipboard history.
final clipboardCountProvider = Provider<int>(
  (ref) => ref.watch(clipboardHistoryProvider).length,
);
