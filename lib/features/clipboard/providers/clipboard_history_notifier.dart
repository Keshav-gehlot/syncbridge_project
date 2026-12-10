import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/clipboard_event.dart';
import '../services/clipboard_service.dart';

class ClipboardHistoryNotifier extends StateNotifier<List<ClipboardEvent>> {
  ClipboardHistoryNotifier(this._prefs) : super([]) {
    _loadHistory();
  }

  final SharedPreferences _prefs;
  static const _historyKey = 'syncbridge_clipboard_history';

  void _loadHistory() {
    final historyJson = _prefs.getStringList(_historyKey) ?? [];
    try {
      final loadedHistory = historyJson
          .map((e) => ClipboardEvent.fromJson(jsonDecode(e)))
          .toList();
      state = loadedHistory;
    } catch (e) {
      // Ignore parsing errors
    }
  }

  void _saveHistory() {
    final historyJson = state.map((e) => jsonEncode(e.toJson())).toList();
    _prefs.setStringList(_historyKey, historyJson);
  }

  void addEvent(ClipboardEvent event) {
    // Keep max 20 events
    final List<ClipboardEvent> newHistory = [event, ...state];
    if (newHistory.length > 20) {
      newHistory.removeRange(20, newHistory.length);
    }
    state = newHistory;
    _saveHistory();
  }

  void clearHistory() {
    state = [];
    _prefs.remove(_historyKey);
  }
}

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden in ProviderScope');
});

final clipboardHistoryProvider = StateNotifierProvider<ClipboardHistoryNotifier, List<ClipboardEvent>>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final notifier = ClipboardHistoryNotifier(prefs);

  final service = ref.watch(clipboardServiceProvider);
  final sub = service.localChanges.listen((event) {
    notifier.addEvent(event);
  });
  
  ref.onDispose(() => sub.cancel());

  return notifier;
});
