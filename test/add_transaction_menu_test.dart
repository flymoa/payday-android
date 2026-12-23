import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/add_button.dart';
import 'package:payday_local/main.dart';
import 'package:payday_local/offline_store.dart';

class _Store extends OfflineStore {
  @override
  Future<Map<String, List<RowData>>> snapshot() async => {'transactions': [], 'categories': []};
}

void main() {
  testWidgets('chooser opens and closes with animations disabled', (tester) async {
    final store = _Store();
    await tester.pumpWidget(MaterialApp(builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
      home: FinanceScreen(store: store, initialData: store.snapshot())));
    await tester.pumpAndSettle();
    for (final type in ['Income', 'Expense']) {
      await tester.tap(find.byType(PaydayAddButton));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('add-$type')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(ValueKey('add-$type')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('save-transaction')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('close-transaction')));
      await tester.pumpAndSettle();
    }
  });
  for (final type in ['Expense', 'Income']) {
    testWidgets('centered chooser opens the $type form', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = _Store();
      await tester.pumpWidget(MaterialApp(home: FinanceScreen(store: store, initialData: store.snapshot())));
      await tester.pumpAndSettle();
      final button = find.byType(PaydayAddButton);
      expect(tester.getCenter(button).dx, closeTo(195, 1));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('add-Expense')), findsOneWidget);
      expect(find.byKey(const ValueKey('add-Income')), findsOneWidget);
      expect(tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns, .125);
      await tester.tap(find.byKey(ValueKey('add-$type')));
      await tester.pumpAndSettle();
      expect(find.text(type == 'Expense' ? 'Add expense' : 'Add income'), findsWidgets);
      expect(find.byKey(const ValueKey('save-transaction')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('chooser closes on outside tap and system back', (tester) async {
    final store = _Store();
    await tester.pumpWidget(MaterialApp(home: FinanceScreen(store: store, initialData: store.snapshot())));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PaydayAddButton));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 200));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('add-Expense')), findsNothing);
    await tester.tap(find.byType(PaydayAddButton));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('add-Expense')), findsNothing);
  });
}
