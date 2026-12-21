import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/app_preferences.dart';
import 'package:payday_local/design_tokens.dart';
import 'package:payday_local/finance.dart';
import 'package:payday_local/home_widget.dart';
import 'package:payday_local/ledger.dart';
import 'package:payday_local/main.dart';

// "Safe to spend" is 0 until money has arrived in the month shown: an Income record, or cash carried in.
// One rule (MonthlyBalance.safeToSpend) feeds the Home hero, the balance sheet and the Android widget.

MonthlyBalance balance({
  int income = 0,
  int expenses = 0,
  int savingsNet = 0,
  int reserveNet = 0,
  int kridiNet = 0,
  int carriedIn = 0,
  int unpaidBills = 250000,
  int savingsGap = 150000,
  int reserveHold = 30000,
  int buffer = 20000,
}) =>
    MonthlyBalance(
        income: income,
        expenses: expenses,
        savingsNet: savingsNet,
        reserveNet: reserveNet,
        kridiNet: kridiNet,
        carriedIn: carriedIn,
        unpaidBills: unpaidBills,
        savingsGap: savingsGap,
        reserveHold: reserveHold,
        buffer: buffer);

String heroAmount(WidgetTester t) => t.widget<Text>(find.byKey(const ValueKey('home-safe-amount'))).textSpan!.toPlainText();

/// Every text inside the hero card, in order.
List<String> heroTexts(WidgetTester t) => [
      for (final w in t.widgetList<Text>(find.descendant(of: find.byKey(const ValueKey('home-hero')), matching: find.byType(Text))))
        w.data ?? w.textSpan?.toPlainText() ?? ''
    ];

Map<String, List<RowData>> fixture({bool income = false, int? carry, int expense = 0}) {
  final m = monthKey(DateTime.now());
  return {
    'budgets': [
      {'month': m, 'category': 'Income plan', 'amount': 900000},
      {'month': m, 'category': 'Savings goal', 'amount': 150000},
    ],
    'bills': [
      {'id': 1, 'code': 'RENT', 'name': 'Rent', 'due': '$m-28', 'amount': 250000, 'category': 'Housing', 'note': ''},
    ],
    'settings': [
      {'key': 'buffer', 'value': '20000'},
      if (carry != null) {'key': cashCarryKey(m), 'value': '$carry'},
    ],
    'transactions': [
      if (income) {'id': 1, 'date': '$m-01', 'type': 'Income', 'category': 'Salary', 'amount': 900000},
      if (expense > 0) {'id': 2, 'date': '$m-02', 'type': 'Expense', 'category': 'Groceries', 'amount': expense},
    ],
  };
}

Future<void> pumpHome(WidgetTester t, Map<String, List<RowData>> d, {String language = 'en', Size size = const Size(360, 900)}) async {
  await t.binding.setSurfaceSize(size);
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(MaterialApp(home: FinanceScreen(initialData: Future.value(d), preferences: AppPreferences(language: language))));
  await t.pumpAndSettle();
}

void main() {
  group('the helper: MonthlyBalance.safeToSpend', () {
    test('nothing arrived: exactly 0, whatever is planned, owed or held', () {
      final b = balance(); // unpaid bills, saving plan, reserve hold and a buffer all exist
      expect(b.safeMode, SafeSpendMode.none);
      expect(b.moneyArrived, isFalse);
      expect(b.safeToSpend, 0);
      expect(b.safe, lessThan(0), reason: 'the old formula would have gone deeply negative');
    });

    test('nothing arrived: spending or moves recorded anyway never push it below 0', () {
      expect(balance(expenses: 40000).safeToSpend, 0);
      expect(balance(savingsNet: 90000, reserveNet: 5000, kridiNet: 7000).safeToSpend, 0);
      // Money released from savings is not "money arrived": still 0 until an Income record or a carry.
      expect(balance(savingsNet: -50000).safeToSpend, 0);
    });

    test('a zero or negative carry is not money that arrived', () {
      expect(balance(carriedIn: 0).safeMode, SafeSpendMode.none);
      expect(balance(carriedIn: -100000).safeMode, SafeSpendMode.none);
      expect(balance(carriedIn: -100000).safeToSpend, 0);
    });

    test('only carried-in cash: the money on hand, with nothing held back', () {
      final b = balance(carriedIn: 500000);
      expect(b.safeMode, SafeSpendMode.onHand);
      expect(b.moneyArrived, isTrue);
      // Bills ahead (2 500), saving plan (1 500), reserve hold (300) and the buffer (200) are ignored.
      expect(b.safeToSpend, 500000);
      expect(b.safeToSpend, b.available);
    });

    test('carried-in cash less spending and money moved out (same signs as the normal formula)', () {
      final b = balance(carriedIn: 500000, expenses: 100000, savingsNet: 50000, reserveNet: 20000, kridiNet: 10000);
      expect(b.safeToSpend, 500000 - 100000 - 50000 - 20000 - 10000);
      // Money taken back out of savings, a reserve or kridi is on hand again.
      expect(balance(carriedIn: 500000, savingsNet: -30000, reserveNet: -5000, kridiNet: -1000).safeToSpend, 536000);
    });

    test('carried-in cash is floored at 0 once spent', () {
      expect(balance(carriedIn: 100000, expenses: 160000).safeToSpend, 0);
      expect(balance(carriedIn: 100000, expenses: 100000).safeToSpend, 0);
    });

    test('an Income record switches to the normal formula, carried cash included', () {
      final b = balance(income: 900000);
      expect(b.safeMode, SafeSpendMode.normal);
      expect(b.safeToSpend, b.safe);
      expect(b.safe, 900000 - 250000 - 150000 - 30000 - 20000);
      final withCarry = balance(income: 900000, carriedIn: 100000, expenses: 20000);
      expect(withCarry.safeToSpend, withCarry.safe);
      expect(withCarry.safe, 900000 + 100000 - 20000 - 250000 - 150000 - 30000 - 20000);
    });

    test('with an income above the bills ahead the figure can still go negative (Home then says it is over)', () {
      expect(balance(income: 300000).safeToSpend, 300000 - 250000 - 150000 - 30000 - 20000);
    });

    test('an income that is not above the bills ahead is shown as the money on hand, nothing held back', () {
      expect(balance(income: 100000).safeToSpend, 100000);
      expect(balance(income: 100000, expenses: 40000).safeToSpend, 60000);
      expect(balance(income: 100000, expenses: 150000).safeToSpend, 0, reason: 'never below 0');
      expect(balance(income: 250000).safeToSpend, 250000, reason: 'equal to the bills is not higher');
      expect(balance(income: 250001).safeMode, SafeSpendMode.normal);
    });
  });

  group('the rule per month, from the records (Ledger)', () {
    final dec1 = DateTime(2026, 12, 1);
    Ledger closedNovember({int? carry, bool decemberIncome = false, int decemberExpense = 0}) => Ledger({
          'transactions': [
            {'id': 1, 'date': '2026-11-03', 'type': 'Income', 'category': 'Salary', 'amount': 1000000},
            if (decemberIncome) {'id': 2, 'date': '2026-12-01', 'type': 'Income', 'category': 'Salary', 'amount': 800000},
            if (decemberExpense > 0) {'id': 3, 'date': '2026-12-02', 'type': 'Expense', 'category': 'Groceries', 'amount': decemberExpense},
          ],
          'budgets': [
            {'month': '2026-12', 'category': 'Income plan', 'amount': 900000},
            {'month': '2026-12', 'category': 'Savings goal', 'amount': 150000},
          ],
          'bills': [
            {'id': 1, 'code': 'RENT', 'name': 'Rent', 'due': '2026-12-28', 'amount': 250000, 'category': 'Housing'},
          ],
          'month_closes': [
            {'month': '2026-11', 'entries_ok': 1, 'balance_ok': 1, 'extra': 0},
          ],
          'settings': [
            {'key': 'buffer', 'value': '20000'},
            if (carry != null) {'key': cashCarryKey('2026-12'), 'value': '$carry'},
          ],
        });

    test('new month after a close with cash carried: the money on hand, nothing held back', () {
      final l = closedNovember(carry: 691534, decemberExpense: 100000);
      expect(l.activeMonth(dec1), '2026-12');
      expect(l.monthlyBalance('2026-12').safeMode, SafeSpendMode.onHand);
      expect(l.safeToSpendNow(dec1), 691534 - 100000);
    });

    test('new month after a close with nothing carried: 0 even with planned income, a bill and a saving plan', () {
      for (final l in [closedNovember(), closedNovember(carry: 0)]) {
        expect(l.activeMonth(dec1), '2026-12');
        expect(l.monthlyBalance('2026-12').unpaidBills, 250000);
        expect(l.safeToSpendNow(dec1), 0);
      }
    });

    test('a deficit carried in is not money either: 0', () {
      expect(closedNovember(carry: -50000).safeToSpendNow(dec1), 0);
    });

    test('the first Income record of the new month switches to the normal figure', () {
      final l = closedNovember(carry: 691534, decemberIncome: true, decemberExpense: 100000);
      final b = l.monthlyBalance('2026-12');
      expect(b.safeMode, SafeSpendMode.normal);
      expect(l.safeToSpendNow(dec1), b.safe);
      expect(b.safe, 800000 + 691534 - 100000 - 250000 - 150000 - 20000);
      expect(closedNovember(decemberIncome: true).safeToSpendNow(dec1), 800000 - 250000 - 150000 - 20000);
    });

    test('an Income record in any category counts, but money released from savings does not', () {
      Ledger one(String type, String category) => Ledger({
            'transactions': [
              {'id': 1, 'date': '2026-12-02', 'type': type, 'category': category, 'amount': 300000},
            ],
            'settings': [
              {'key': 'buffer', 'value': '0'},
            ],
          });
      expect(one('Income', 'Gifts').safeToSpendNow(dec1), 300000);
      expect(one('Income', 'My own category').safeToSpendNow(dec1), 300000);
      expect(one('Savings in', 'Savings').safeToSpendNow(dec1), 0);
    });

    test('the Android widget pushes exactly this figure', () {
      String shown(Ledger l) => homeWidgetText(
              showAmount: true, appLock: false, safeToSpend: '${l.safeToSpendNow(dec1)}', translate: (s) => s)
          .body;
      expect(shown(closedNovember()), '0', reason: 'nothing arrived: the widget says 0, like Home');
      expect(shown(closedNovember(carry: 691534)), '691534');
      expect(shown(closedNovember(decemberIncome: true)), '${800000 - 250000 - 150000 - 20000}');
    });
  });

  group('the hero on Home', () {
    testWidgets('no income and no carry: exactly 0,00 DH, not red, no message, other figures stay real', (t) async {
      await pumpHome(t, fixture());
      expect(heroAmount(t), '0,00 DH');
      expect(find.byKey(const ValueKey('home-overspent')), findsNothing);
      expect(find.textContaining('Over by'), findsNothing);
      expect(find.textContaining('salary'), findsNothing);
      expect(find.textContaining('Counting'), findsNothing);
      expect(find.byKey(const ValueKey('home-waiting-salary')), findsNothing);
      // Not the warning colour.
      final amount = t.widget<Text>(find.byKey(const ValueKey('home-safe-amount')));
      expect(amount.style!.color, isNot(PaydayColors.heroOver));
      // Only the usual hero texts: title, payday countdown, the amount and the three figures.
      final texts = heroTexts(t).where((s) => s.isNotEmpty).toList();
      expect(texts.first, 'Safe to spend');
      expect(texts, containsAll(['Income', 'Spent', 'Bills ahead']));
      expect(texts.any((s)=>s.startsWith('Money used:')), isTrue, reason: 'explain the usage bar');
      expect(texts.length, 10, reason: 'title, payday, amount, usage label, 3 labels, 3 values: $texts');
      // Bills ahead still shows the real 2 500,00 DH; income and spent are 0.
      expect(texts, contains('2 500,00 DH'));
      expect(t.takeException(), isNull);
    });

    testWidgets('planned income, a saving plan, bills and the buffer do not touch it', (t) async {
      final d = fixture();
      d['settings'] = [
        {'key': 'buffer', 'value': '999900'}
      ];
      await pumpHome(t, d);
      expect(heroAmount(t), '0,00 DH');
    });

    testWidgets('the first income logged brings the normal figure straight away', (t) async {
      await pumpHome(t, fixture(income: true));
      // 9 000 - 2 500 bill - 1 500 saving plan - 200 buffer
      expect(heroAmount(t), '4 800,00 DH');
      expect(find.byKey(const ValueKey('home-overspent')), findsNothing);
    });

    testWidgets('only carried-in cash: what is on hand, ignoring bills, the plan and the buffer', (t) async {
      await pumpHome(t, fixture(carry: 500000, expense: 120000));
      expect(heroAmount(t), '3 800,00 DH');
      expect(find.text('Money on hand'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-on-hand-warning')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-overspent')), findsNothing);
    });

    testWidgets('carried-in cash that is already spent shows 0,00 DH, never "Over by"', (t) async {
      await pumpHome(t, fixture(carry: 100000, expense: 160000));
      expect(heroAmount(t), '0,00 DH');
      expect(find.textContaining('Over by'), findsNothing);
    });

    testWidgets('with an income above the bills the normal over-budget line still appears when commitments exceed it', (t) async {
      final d = fixture();
      (d['transactions'] as List).add({'id': 1, 'date': '${monthKey(DateTime.now())}-01', 'type': 'Income', 'category': 'Salary', 'amount': 300000});
      await pumpHome(t, d);
      expect(find.byKey(const ValueKey('home-overspent')), findsOneWidget);
    });

    testWidgets('a small income (not above the bills ahead) shows as the big figure, with no held-back deductions', (t) async {
      final d = fixture();
      (d['transactions'] as List).add({'id': 1, 'date': '${monthKey(DateTime.now())}-01', 'type': 'Income', 'category': 'Salary', 'amount': 100000});
      await pumpHome(t, d);
      expect(RegExp(r'^1\D000,00 DH$').hasMatch(heroAmount(t)), isTrue, reason: 'the income entered is the hero figure: ${heroAmount(t)}');
      expect(find.byKey(const ValueKey('home-overspent')), findsNothing);
      expect(find.textContaining('Over by'), findsNothing);
    });

    for (final language in ['fr', 'ar']) {
      testWidgets('the 0 hero fits at double text size ($language)', (t) async {
        t.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpHome(t, fixture(), language: language, size: const Size(360, 780));
        expect(find.byKey(const ValueKey('home-safe-amount')), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  });

  group('the balance sheet agrees with the hero', () {
    Future<void> openSheet(WidgetTester t) async {
      await t.tap(find.byKey(const ValueKey('home-hero')));
      await t.pumpAndSettle();
    }

    Finder inSheet(Finder f) => find.descendant(of: find.byType(BottomSheet), matching: f);

    testWidgets('nothing arrived: Safe to spend 0, and no commitment rows that would contradict it', (t) async {
      await pumpHome(t, fixture());
      await openSheet(t);
      expect(inSheet(find.text('Safe to spend')), findsNWidgets(2), reason: 'the sheet title and the Safe to spend row');
      expect(inSheet(find.text('0,00 DH')), findsWidgets);
      for (final contradicting in [
        'Unpaid bills, including overdue',
        'Savings goal still to fund',
        'Reserve contributions still to fund',
        'Cash buffer',
      ]) {
        expect(inSheet(find.text(contradicting)), findsNothing, reason: contradicting);
      }
      expect(find.textContaining('Planned income'), findsNothing);
      expect(find.textContaining('exceed available money'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('carried-in cash: the Safe to spend row equals the hero', (t) async {
      await pumpHome(t, fixture(carry: 500000, expense: 120000));
      expect(heroAmount(t), '3 800,00 DH');
      await openSheet(t);
      expect(inSheet(find.text('Carried from last month')), findsOneWidget);
      expect(inSheet(find.text('3 800,00 DH')), findsNWidgets(2), reason: 'Available and Safe to spend');
      expect(inSheet(find.text('Cash buffer')), findsNothing);
      expect(inSheet(find.text('Money on hand')), findsNWidgets(2));
      expect(inSheet(find.text('Bills and other commitments are not deducted from this amount.')), findsOneWidget);
    });

    testWidgets('Kridi movements reconcile with the available total in either direction', (t) async {
      for (final entry in [(kridiOut, 10000, '−100,00 DH', '4 900,00 DH'), (kridiIn, 10000, '+ 100,00 DH', '5 100,00 DH')]) {
        final d = fixture(carry: 500000);
        d['transactions']!.add({'id': 9, 'date': '${monthKey(DateTime.now())}-02', 'type': entry.$1, 'category': 'Other', 'amount': entry.$2});
        await pumpHome(t, d);
        await openSheet(t);
        expect(inSheet(find.text('Net Kridi movements')), findsOneWidget);
        expect(inSheet(find.text(entry.$3)), findsOneWidget);
        expect(inSheet(find.text(entry.$4)), findsNWidgets(2));
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
      }
    });

    testWidgets('income logged: the full breakdown comes back', (t) async {
      await pumpHome(t, fixture(income: true));
      await openSheet(t);
      for (final row in ['Unpaid bills, including overdue', 'Savings goal still to fund', 'Cash buffer']) {
        expect(inSheet(find.text(row)), findsOneWidget, reason: row);
      }
      expect(inSheet(find.text('4 800,00 DH')), findsOneWidget);
    });
  });
}
