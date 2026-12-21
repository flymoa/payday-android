import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/main.dart';
import 'package:payday_local/finance.dart';

void main() {
 for (final brightness in Brightness.values) {
  testWidgets('over-budget dashboard row shows spending and limit in ${brightness.name}', (t) async {
   await t.binding.setSurfaceSize(const Size(360, 900));
   addTearDown(() => t.binding.setSurfaceSize(null));
   final month = monthKey(DateTime.now());
   final data = <String, List<RowData>>{
    'transactions': [{'id': 1, 'date': '$month-01', 'type': 'Expense', 'category': 'Groceries', 'description': 'Shop', 'amount': 12500}],
    'budgets': [{'month': month, 'category': 'Groceries', 'amount': 10000}],
    'categories': [{'name': 'Groceries', 'group_name': 'Essential'}],
   };
   await t.pumpWidget(MaterialApp(theme: ThemeData(brightness: brightness), home: FinanceScreen(initialData: Future.value(data))));
   await t.pumpAndSettle();
   await t.ensureVisible(find.byKey(const ValueKey('home-budget-context-Groceries')));
   expect(find.text('Spent 125 DH of 100 DH'), findsOneWidget);
   expect(find.text('Over by 25 DH'), findsOneWidget);
   expect(t.takeException(), isNull);
  });
 }
}
