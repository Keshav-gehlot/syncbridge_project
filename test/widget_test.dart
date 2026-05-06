// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:syncbridge/app/app.dart';
import 'package:syncbridge/features/clipboard/providers/clipboard_history_notifier.dart';
import 'package:syncbridge/features/clipboard/services/clipboard_service.dart';

class _MockClipboardService extends Mock implements ClipboardService {}

void main() {
  testWidgets('renders onboarding entry point', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final mockClipboardService = _MockClipboardService();
    when(() => mockClipboardService.localChanges)
        .thenAnswer((_) => const Stream.empty());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          clipboardServiceProvider.overrideWithValue(mockClipboardService),
        ],
        child: SyncBridgeApp(),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('SyncBridge'), findsAtLeastNWidgets(1));
    expect(find.text('Get Started'), findsOneWidget);
  });
}
