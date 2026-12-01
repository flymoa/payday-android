import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/main.dart';

void main() {
  Future<List<String>> pump(WidgetTester t, {String start = 'en', double scale = 1}) async {
    final picked = <String>[];
    await t.pumpWidget(MaterialApp(home: MediaQuery(
      data: MediaQueryData(size: const Size(360, 780), textScaler: TextScaler.linear(scale)),
      child: Scaffold(body: Center(child: LanguageSlider(language: start, onChanged: picked.add))))));
    return picked;
  }

  testWidgets('shows English, العربية, Français in one row and taps pick them', (t) async {
    final picked = await pump(t);
    final x = ['English', 'العربية', 'Français'].map((s) => t.getCenter(find.text(s)).dx).toList();
    expect(x[0] < x[1] && x[1] < x[2], isTrue);
    await t.tap(find.text('Français'));
    await t.tap(find.text('العربية'));
    expect(picked, ['fr', 'ar']);
  });

  testWidgets('dragging the highlight slides between languages', (t) async {
    final picked = await pump(t);
    final box = find.byKey(const ValueKey('welcome-language-slider'));
    await t.drag(box, const Offset(220, 0));
    expect(picked.last, 'fr');
    expect(t.takeException(), isNull);
  });

  testWidgets('fits at double text size', (t) async {
    await pump(t, scale: 2);
    expect(t.takeException(), isNull);
  });
}
