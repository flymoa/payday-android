import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> navigateTo(WidgetTester tester, int page, [int tab = 0]) async {
  final logo = find.byKey(const ValueKey('open-navigation'));
  if (find.byKey(const ValueKey('navigation-drawer')).evaluate().isNotEmpty) {
    // The caller already opened the drawer.
  } else if (logo.evaluate().isNotEmpty) {
    await tester.tap(logo);
  } else {
    await tester.dragFrom(const Offset(1, 350), const Offset(250, 0));
  }
  await tester.pumpAndSettle();
  if (page == 0) {
    await tester.tap(find.byKey(const ValueKey('nav-home')));
  } else {
    final group = find.byKey(ValueKey('nav-group-$page'));
    if (group.evaluate().isEmpty) {
      final scrollable = find.descendant(of: find.byKey(const ValueKey('navigation-drawer')), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(group, 180, scrollable: scrollable);
      await tester.pumpAndSettle();
    }
    final destination = find.byKey(ValueKey('nav-$page-$tab'));
    if (destination.evaluate().isEmpty) {
      final header = find.descendant(of: find.byKey(ValueKey('nav-group-$page')), matching: find.byType(ListTile)).first;
      await tester.ensureVisible(header);
      await tester.pumpAndSettle();
      await tester.tap(header);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(destination);
    await tester.pumpAndSettle();
    await tester.tap(destination);
  }
  await tester.pumpAndSettle();
}
