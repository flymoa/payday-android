import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:payday_local/app_preferences.dart';
import 'package:payday_local/main.dart';

void main() {
  testWidgets('the logo and Payday title stay put when the language changes', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => t.binding.setSurfaceSize(null));
    var prefs = const AppPreferences();
    late StateSetter set;
    await t.pumpWidget(MaterialApp(
      supportedLocales: const [Locale('en'), Locale('fr'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: StatefulBuilder(builder: (c, s) {
        set = s;
        return WelcomeFlow(
            preferences: prefs, onPreferences: (p) async => s(() => prefs = p),
            onFinish: (_) async {}, onRestore: () async {});
      })));
    await t.pumpAndSettle();
    final tops = <double>[];
    for (final language in ['en', 'fr', 'ar', 'en']) {
      set(() => prefs = prefs.copyWith(language: language));
      await t.pumpAndSettle();
      tops.add(t.getTopLeft(find.text('Payday')).dy);
    }
    expect(tops.toSet().length, 1, reason: 'logo title moved between languages: $tops');
    expect(t.takeException(), isNull);
  });
}
