import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> navigateTo(WidgetTester tester, int page, [int tab = 0]) async {
  final logo = find.byKey(const ValueKey('open-navigation'));
  if (logo.evaluate().isNotEmpty) {
    await tester.tap(logo);
  } else {
    await tester.dragFrom(const Offset(1, 350), const Offset(250, 0));
  }
  await tester.pumpAndSettle();
  if (page == 0) {
    await tester.tap(find.byKey(const ValueKey('nav-home')));
  } else {
    final destination = find.byKey(ValueKey('nav-$page-$tab'));
    if (destination.evaluate().isEmpty) {
      await tester.ensureVisible(find.byKey(ValueKey('nav-group-$page')));
      await tester.tap(find.byKey(ValueKey('nav-group-$page')));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(destination);
    await tester.tap(destination);
  }
  await tester.pumpAndSettle();
}
