import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/app_preferences.dart';
import 'package:payday_local/finance.dart';
import 'package:payday_local/main.dart';

const caption = 'Counting your planned income until your salary arrives';

String heroText(WidgetTester t) => t
    .widgetList<RichText>(find.descendant(of: find.byKey(const ValueKey('home-hero')), matching: find.byType(RichText)))
    .map((r) => r.text.toPlainText())
    .join('|');

Map<String, List<RowData>> data({required bool salaryLogged}) {
  final m = monthKey(DateTime.now());
  return {
    'budgets': [
      {'month': m, 'category': 'Income plan', 'amount': 900000},
      {'month': m, 'category': 'Savings goal', 'amount': 150000},
    ],
    'bills': [
      {'id': 1, 'code': 'RENT', 'name': 'Rent', 'due': '$m-28', 'amount': 250000, 'category': 'Housing', 'note': ''},
    ],
    'transactions': [
      if (salaryLogged) {'id': 1, 'date': '$m-01', 'type': 'Income', 'category': 'Salary', 'amount': 900000},
    ],
  };
}

void main() {
  const none = MonthlyBalance(income: 0, expenses: 0, savingsNet: 0, reserveNet: 0, unpaidBills: 250000, savingsGap: 150000, reserveHold: 0, buffer: 20000);

  test('waiting for the salary counts the plan, and only until some income is logged', () {
    expect(none.safe, -420000);
    expect(none.waitingForSalary(900000), isTrue);
    expect(none.safeCountingPlan(900000), 900000 - 150000 - 250000 - 20000);
    expect(none.safeCountingPlan(0), none.safe, reason: 'no plan: nothing to count');
    const paid = MonthlyBalance(income: 900000, expenses: 0, savingsNet: 0, reserveNet: 0, unpaidBills: 250000, savingsGap: 150000, reserveHold: 0, buffer: 20000);
    expect(paid.waitingForSalary(900000), isFalse);
    expect(paid.safeCountingPlan(900000), paid.safe);
    expect(paid.safe, 480000);
  });

  testWidgets('Home counts the planned income with a calm caption while no salary is logged', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(home: FinanceScreen(initialData: Future.value(data(salaryLogged: false)))));
    await t.pumpAndSettle();
    expect(heroText(t), matches(RegExp(r'4[\s  ]?800')));
    expect(find.text(caption), findsOneWidget);
    expect(find.byKey(const ValueKey('home-overspent')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('once the salary is logged Home shows the normal figure and no caption', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(home: FinanceScreen(initialData: Future.value(data(salaryLogged: true)))));
    await t.pumpAndSettle();
    expect(heroText(t), matches(RegExp(r'4[\s  ]?800')));
    expect(find.text(caption), findsNothing);
    expect(find.byKey(const ValueKey('home-overspent')), findsNothing);
  });

  testWidgets('a plan that is itself negative still shows the over-budget line', (t) async {
    final m = monthKey(DateTime.now());
    final d = data(salaryLogged: false);
    d['budgets'] = [
      {'month': m, 'category': 'Income plan', 'amount': 100000},
    ];
    await t.binding.setSurfaceSize(const Size(360, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(home: FinanceScreen(initialData: Future.value(d))));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-overspent')), findsOneWidget);
    expect(find.text(caption), findsNothing);
  });

  for (final language in ['fr', 'ar']) {
    testWidgets('the waiting caption fits at double text size ($language)', (t) async {
      await t.binding.setSurfaceSize(const Size(360, 780));
      t.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(() {
        t.binding.setSurfaceSize(null);
        t.platformDispatcher.clearTextScaleFactorTestValue();
      });
      await t.pumpWidget(MaterialApp(home: FinanceScreen(initialData: Future.value(data(salaryLogged: false)), preferences: AppPreferences(language: language))));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('home-waiting-salary')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
