import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/app_preferences.dart';
import 'package:payday_local/brand.dart';
import 'package:payday_local/main.dart';

void main() {
  testWidgets('Arabic keeps the home and sidebar brand in the English position', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    Future<List<Offset>> positions(String language) async {
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(PaydayLocal(
        key: ValueKey(language),
        initialData: Future.value(<String, List<RowData>>{}),
        preferencesWriter: (_) async {},
        initialPreferences: AppPreferences(language: language),
      ));
      await t.pumpAndSettle();
      final homeBrand = find.descendant(of: find.byKey(const ValueKey('open-navigation')), matching: find.byType(PaydayBrand));
      final homeMark = find.descendant(of: homeBrand, matching: find.byType(PaydayMark));
      final settings = find.byKey(const ValueKey('home-settings-button'));
      final bell = find.byKey(const ValueKey('home-bell-button'));
      final result = [t.getTopLeft(homeBrand), t.getTopLeft(homeMark), t.getTopLeft(settings), t.getTopLeft(bell)];
      await t.tap(find.byKey(const ValueKey('open-navigation')));
      await t.pumpAndSettle();
      final drawer = find.byKey(const ValueKey('navigation-drawer'));
      final drawerBrand = find.descendant(of: drawer, matching: find.byType(PaydayBrand));
      final drawerMark = find.descendant(of: drawerBrand, matching: find.byType(PaydayMark));
      result.addAll([t.getTopLeft(drawerBrand), t.getTopLeft(drawerMark)]);
      if (language == 'ar') {
        expect(Directionality.of(t.element(drawer)), TextDirection.rtl);
        expect(find.text('السجل'), findsOneWidget);
      }
      expect(t.takeException(), isNull);
      return result;
    }
    final english = await positions('en');
    final arabic = await positions('ar');
    for (var i = 0; i < english.length; i++) {
      expect(arabic[i].dx, closeTo(english[i].dx, 0.1), reason: 'horizontal position $i');
      expect(arabic[i].dy, closeTo(english[i].dy, 1.0), reason: 'vertical position $i');
    }
  });
}
