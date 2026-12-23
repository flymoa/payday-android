import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/app_preferences.dart';
import 'package:payday_local/main.dart';

void main() {
  for (final language in ['en', 'fr', 'ar']) {
    testWidgets('bottom navigation labels stay on one line ($language)', (t) async {
      await t.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(PaydayLocal(
          initialData: Future.value(<String, List<RowData>>{}),
          preferencesWriter: (_) async {},
          initialPreferences: AppPreferences(language: language)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('open-navigation')));
      await t.pumpAndSettle();
      for (final group in [1, 2, 3]) {
        expect(find.byKey(ValueKey('nav-group-$group')), findsOneWidget);
      }
      expect(t.takeException(), isNull);
    });
  }
}
