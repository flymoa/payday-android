import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/brand.dart';
import 'package:payday_local/opening.dart';
import 'package:payday_local/spec_icon_data.dart';
import 'package:payday_local/spec_icons.dart';
import 'package:payday_local/zellige.dart';

void main() {
  test('the design system ships 30 category and 24 UI icons, each with paths', () {
    expect(paydayCategorySpecIds, hasLength(30));
    expect(paydayUiSpecIds, hasLength(24));
    expect(paydaySpecIcons, hasLength(54));
    for (final parts in paydaySpecIcons.values) {
      expect(parts, isNotEmpty);
    }
  });

  test('every spec icon paints in light, dark, accent and one-colour modes', () {
    for (final id in paydaySpecIcons.keys) {
      for (final dark in [false, true]) {
        for (final accent in [specIconAccent(dark), null]) {
          final recorder = ui.PictureRecorder();
          SpecIconPainter(id, ink: specIconInk(dark), accent: accent, mirror: dark)
              .paint(Canvas(recorder), const Size(24, 24));
          recorder.endRecording().dispose();
        }
      }
    }
  });

  test('categories map to the Moroccan spec icons in English, French and Arabic', () {
    expect(specIconForCategory('Hanout'), 'hanout');
    expect(specIconForCategory('Carnet épicier'), 'hanout');
    expect(specIconForCategory('Car fuel'), 'fuel');
    expect(specIconForCategory('Petit taxi'), 'petit-taxi');
    expect(specIconForCategory('Maroc Telecom'), 'phone');
    expect(specIconForCategory('Internet'), 'internet');
    expect(specIconForCategory('Ramadan'), 'ramadan');
    expect(specIconForCategory('رمضان'), 'ramadan');
    expect(specIconForCategory('Aïd al-Adha'), 'aid-adha');
    expect(specIconForCategory('Eid al-Adha'), 'aid-adha');
    expect(specIconForCategory('عيد الأضحى'), 'aid-adha');
    expect(specIconForCategory('Rentrée scolaire'), 'back-to-school');
    expect(specIconForCategory('Daret'), 'daret');
    expect(specIconForCategory('Housing'), 'rent');
    expect(specIconForCategory('Groceries'), 'groceries');
    expect(specIconForCategory('Transport'), 'petit-taxi');
    expect(specIconForCategory('Debt payment'), 'kridi');
    expect(specIconForCategory('Salary'), 'salary');
    expect(specIconForCategory('Other'), 'other');
  });

  test('words inside other words do not trigger a seasonal or phone icon', () {
    expect(specIconForCategory('Société générale'), isNot('summer'));
    expect(specIconForCategory('Automobile'), isNot('phone'));
    expect(specIconForCategory('سعيد'), isNull);
  });

  test('categories the spec does not cover keep the app glyph', () {
    expect(specIconForCategory('Leisure'), isNull);
    expect(specIconForCategory('Pets'), isNull);
    expect(specIconForCategory('Zxq'), isNull);
  });

  test('only Ramadan and Aïd goals count as seasonal', () {
    expect(isSeasonalGoal('Ramadan'), isTrue);
    expect(isSeasonalGoal('Aïd al-Adha'), isTrue);
    expect(isSeasonalGoal('عيد الأضحى'), isTrue);
    expect(isSeasonalGoal('Emergency fund'), isFalse);
    expect(isSeasonalGoal('Summer'), isFalse);
  });

  test('directional controls and the add button keep the app glyphs', () {
    for (final icon in [Icons.add, Icons.close, Icons.chevron_left, Icons.chevron_right, Icons.arrow_back]) {
      expect(specIconForIcon(icon), isNull);
    }
    expect(specIconForIcon(Icons.space_dashboard_outlined), 'home');
    expect(specIconForIcon(Icons.savings_outlined), 'money');
  });

  testWidgets('the mark and the zellige band render in both themes', (t) async {
    for (final brightness in Brightness.values) {
      await t.pumpWidget(MaterialApp(theme: ThemeData(brightness: brightness),
          home: const Scaffold(body: Column(children: [PaydayMark(size: 64), PaydayBrand(), ZelligeStrip()]))));
      expect(find.byType(PaydayMark), findsNWidgets(2));
      expect(t.takeException(), isNull);
    }
  });

  test('the opening animation paints every frame', () {
    for (var p = 0.0; p <= 1.0; p += .05) {
      for (final dark in [false, true]) {
        final recorder = ui.PictureRecorder();
        PaydayOpeningPainter(progress: p, dark: dark).paint(Canvas(recorder), const Size(280, 230));
        recorder.endRecording().dispose();
      }
    }
  });
}
