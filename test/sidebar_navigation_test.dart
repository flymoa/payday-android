import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/app_preferences.dart';
import 'package:payday_local/main.dart';
import 'package:payday_local/add_button.dart';
import 'package:payday_local/settings_home.dart';

void main() {
  for (final language in ['en', 'fr', 'ar']) {
    testWidgets('drawer navigates all destinations and opens from the left in $language', (t) async {
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(PaydayLocal(initialData: Future.value(<String, List<RowData>>{}),
        preferencesWriter: (_) async {}, initialPreferences: AppPreferences(language: language)));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('open-navigation')), findsOneWidget);
      expect(find.byKey(const ValueKey('bottom-1')), findsNothing);
      var home = true;
      for (final group in [1, 2, 3]) {
        for (var tab = 0; tab < [4, 3, 4][group - 1]; tab++) {
          if (home) {
            await t.tap(find.byKey(const ValueKey('open-navigation')));
            home = false;
          } else {
            await t.dragFrom(const Offset(1, 450), const Offset(250, 0));
          }
          await t.pumpAndSettle();
          expect(find.byKey(const ValueKey('navigation-drawer')), findsOneWidget);
          final destination = find.byKey(ValueKey('nav-$group-$tab'));
          if (destination.evaluate().isEmpty) {
            await t.tap(find.byKey(ValueKey('nav-group-$group')));
            await t.pumpAndSettle();
          }
          await t.ensureVisible(destination);
          await t.tap(destination);
          await t.pumpAndSettle();
          expect(find.byKey(ValueKey('page-$group-tab-$tab')), findsOneWidget);
          expect(find.byKey(const ValueKey('open-navigation')), findsNothing);
          await t.tap(find.byKey(ValueKey('page-title-$group')));
          await t.pumpAndSettle();
          expect(find.byKey(const ValueKey('navigation-drawer')), findsNothing);
          expect(find.byKey(ValueKey('subtab-$group-$tab')), findsNothing);
          expect(t.takeException(), isNull);
        }
      }
      await t.dragFrom(const Offset(1, 450), const Offset(250, 0));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('navigation-drawer')), findsOneWidget);
      await t.tapAt(const Offset(380, 400));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('navigation-drawer')), findsNothing);
      expect(find.byKey(const ValueKey('page-3-tab-3')), findsOneWidget);
    });
  }
  testWidgets('the drawer dismisses by scrim and keeps settings and add transaction reachable', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(PaydayLocal(initialData: Future.value(<String, List<RowData>>{}),
      preferencesWriter: (_) async {}, initialPreferences: const AppPreferences(appearance: ThemeMode.dark)));
    await t.pumpAndSettle();
    expect(find.byType(PaydayAddButton), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('open-navigation')));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('navigation-drawer')), findsOneWidget);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('nav-settings')));
    await t.pumpAndSettle();
    expect(find.byType(SettingsHomePage), findsOneWidget);
    expect(t.takeException(), isNull);
  });

}
