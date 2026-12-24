import 'navigation_test_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/finance.dart';
import 'package:payday_local/main.dart';

void main() {
  final now = DateTime.now();
  final month = monthKey(now);
  final data = <String, List<RowData>>{
    'transactions': [
      {'id': 1, 'date': dayKey(now), 'type': 'Expense', 'category': 'Groceries', 'description': 'Shop', 'amount': 1000},
    ],
    'categories': [
      {'name': 'Groceries', 'group_name': 'Spending'},
      {'name': 'Transport', 'group_name': 'Spending'},
    ],
    'budgets': [
      {'month': month, 'category': 'Groceries', 'amount': 5000},
    ],
  };

  testWidgets('inactive budget categories remain accessible', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: FinanceScreen(initialData: Future.value(data))));
    await tester.pumpAndSettle();
    await navigateTo(tester, 2);
    expect(find.byKey(const ValueKey('home-category-Groceries')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-category-Transport')), findsNothing);
    final more = find.byKey(const ValueKey('budget-other-categories'));
    await tester.ensureVisible(more);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-category-Transport')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('clearing an unsuccessful search restores records', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: FinanceScreen(initialData: Future.value(data))));
    await tester.pumpAndSettle();
    await navigateTo(tester, 1);
    await tester.enterText(find.widgetWithText(TextField, 'Search records'), 'no match');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('records-clear-filters')));
    await tester.pumpAndSettle();
    expect(find.text('Shop'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
