import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:payday_local/add_button.dart';
import 'package:payday_local/app_preferences.dart';
import 'package:payday_local/finance.dart';
import 'package:payday_local/ledger.dart';
import 'package:payday_local/localization.dart';
import 'package:payday_local/main.dart';
import 'package:payday_local/offline_store.dart';
import 'package:payday_local/v3_logic.dart';
import 'package:payday_local/wallets.dart';

// An expense bigger than the money recorded for its month is not saved: a dialog offers "Add money".
// These tests run the real form against a real (in-memory) database.

class GuardStore extends OfflineStore {
  GuardStore(Database d) : super(database: d);
  @override
  Future<void> close() async {}
}

final thisMonth = monthKey(DateTime.now());
String day(int d) => '$thisMonth-${d.toString().padLeft(2, '0')}';

Future<Database> guardDb({
  List<Map<String, Object?>> transactions = const [],
  List<Map<String, Object?>> bills = const [],
  Map<String, String> settings = const {},
  List<Map<String, Object?>> closes = const [],
  List<Map<String, Object?>> budgets = const [],
}) async {
  final db = await databaseFactoryFfiNoIsolate.openDatabase(inMemoryDatabasePath);
  for (final sql in [
    'CREATE TABLE transactions(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, type TEXT NOT NULL, category TEXT NOT NULL, description TEXT NOT NULL DEFAULT "", amount INTEGER NOT NULL, note TEXT NOT NULL DEFAULT "", bill_id TEXT NOT NULL DEFAULT "", account TEXT NOT NULL DEFAULT "Cash")',
    'CREATE TABLE budgets(month TEXT NOT NULL, category TEXT NOT NULL, amount INTEGER NOT NULL, PRIMARY KEY(month, category))',
    'CREATE TABLE categories(name TEXT PRIMARY KEY, group_name TEXT NOT NULL)',
    'CREATE TABLE goals(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL UNIQUE, target INTEGER NOT NULL)',
    'CREATE TABLE allocations(id INTEGER PRIMARY KEY AUTOINCREMENT, month TEXT NOT NULL, goal_id INTEGER NOT NULL, amount INTEGER NOT NULL)',
    'CREATE TABLE bills(id INTEGER PRIMARY KEY AUTOINCREMENT, code TEXT NOT NULL UNIQUE, name TEXT NOT NULL, due TEXT NOT NULL, amount INTEGER NOT NULL, category TEXT NOT NULL, note TEXT NOT NULL DEFAULT "", repeat_monthly INTEGER NOT NULL DEFAULT 0)',
    'CREATE TABLE month_closes(month TEXT PRIMARY KEY, entries_ok INTEGER NOT NULL DEFAULT 0, balance_ok INTEGER NOT NULL DEFAULT 0, extra INTEGER NOT NULL DEFAULT 0, opening_balance INTEGER NOT NULL DEFAULT 0)',
    'CREATE TABLE reserves(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, target INTEGER NOT NULL, funded INTEGER NOT NULL DEFAULT 0, due TEXT NOT NULL, start_month TEXT NOT NULL)',
    'CREATE TABLE reserve_movements(id INTEGER PRIMARY KEY AUTOINCREMENT, reserve_id INTEGER NOT NULL, date TEXT NOT NULL, kind TEXT NOT NULL, amount INTEGER NOT NULL, note TEXT NOT NULL DEFAULT "")',
    'CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  ]) {
    await db.execute(sql);
  }
  for (final c in ['Groceries', 'Housing', 'Transport']) {
    await db.insert('categories', {'name': c, 'group_name': 'Essential'});
  }
  for (final t in transactions) {
    await db.insert('transactions', t);
  }
  for (final b in bills) {
    await db.insert('bills', b);
  }
  for (final b in budgets) {
    await db.insert('budgets', b);
  }
  for (final c in closes) {
    await db.insert('month_closes', c);
  }
  for (final e in settings.entries) {
    await db.insert('settings', {'key': e.key, 'value': e.value});
  }
  return db;
}

Map<String, Object?> income(int cents, {int? id, String? date}) =>
    {'id': ?id, 'date': date ?? day(1), 'type': 'Income', 'category': 'Salary', 'amount': cents};
Map<String, Object?> expense(int cents, {int? id, String? date, String description = 'Lunch', String account = 'Cash'}) =>
    {'id': ?id, 'date': date ?? day(2), 'type': 'Expense', 'category': 'Groceries', 'description': description, 'amount': cents, 'account': account};

Future<List<Map<String, Object?>>> rows(Database db, String type) => db.query('transactions', where: 'type=?', whereArgs: [type], orderBy: 'id');

Future<void> pumpApp(WidgetTester t, Database db, {String language = 'en', Size size = const Size(360, 900)}) async {
  await t.binding.setSurfaceSize(size);
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(MaterialApp(
      locale: Locale(language),
      supportedLocales: const [Locale('en'), Locale('fr'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: FinanceScreen(store: GuardStore(db), preferences: AppPreferences(language: language))));
  await t.pumpAndSettle();
}

Finder key(String k) => find.byKey(ValueKey(k));
/// A text inside the "not enough money" dialog (Home shows amounts too).
Finder inDialog(String text) => find.descendant(of: key('month-short-dialog'), matching: find.text(text));
Finder get save => key('save-transaction').last;

Future<void> openNewForm(WidgetTester t) async {
  await t.tap(find.byType(PaydayAddButton));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const ValueKey('add-Expense')));await t.pumpAndSettle();
}

Future<void> pick(WidgetTester t, String category) async {
  final tile = find.descendant(of: key('transaction-category-grid'), matching: find.text(category));
  await t.ensureVisible(tile);
  await t.pumpAndSettle();
  await t.tap(tile);
  await t.pumpAndSettle();
}

Future<void> typeAmount(WidgetTester t, String text, {String label = 'Amount (DH)'}) async {
  await t.enterText(find.widgetWithText(TextField, label).last, text);
  await t.pump();
}

Future<void> tapSave(WidgetTester t) async {
  await t.tap(save);
  await t.pumpAndSettle();
}

/// New expense of [amount] DH in Groceries, up to and including the tap on Save.
Future<void> saveNewExpense(WidgetTester t, String amount) async {
  await openNewForm(t);
  await typeAmount(t, amount);
  await pick(t, 'Groceries');
  await tapSave(t);
}

void main() {
  sqfliteFfiInit();

  group('blocked', () {
    testWidgets('no money recorded: nothing is saved, the dialog explains, Cancel keeps the form open', (t) async {
      final db = await guardDb();
      addTearDown(db.close);
      await pumpApp(t, db);
      await saveNewExpense(t, '50');
      expect(key('month-short-dialog'), findsOneWidget);
      expect(find.text('Not enough money'), findsOneWidget);
      expect(find.textContaining('more than the money recorded for'), findsOneWidget);
      expect(find.text('Add money'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      // Money recorded 0, this expense 50, missing 50.
      expect(inDialog('0,00 DH'), findsOneWidget, reason: 'money recorded');
      expect(inDialog('50,00 DH'), findsNWidgets(2), reason: 'this expense and the missing part');
      expect(await rows(db, 'Expense'), isEmpty);
      await t.tap(key('month-short-cancel'));
      await t.pumpAndSettle();
      expect(key('month-short-dialog'), findsNothing);
      expect(key('save-transaction'), findsOneWidget, reason: 'the expense form stays open');
      expect(await rows(db, 'Expense'), isEmpty);
      expect(t.takeException(), isNull);
    });

    testWidgets('Add money opens an income form with the missing amount; once saved, the expense saves', (t) async {
      final db = await guardDb(transactions: [income(2000, id: 1)]);
      addTearDown(db.close);
      await pumpApp(t, db);
      await saveNewExpense(t, '50'); // 20 DH recorded, 30 DH missing
      expect(inDialog('20,00 DH'), findsOneWidget);
      expect(inDialog('30,00 DH'), findsOneWidget);
      await t.tap(key('month-short-add'));
      await t.pumpAndSettle();
      expect(key('month-short-dialog'), findsNothing);
      expect(key('save-transaction'), findsNWidgets(2), reason: 'income form on top of the expense form');
      expect(find.text('Add income'), findsOneWidget);
      expect(t.widget<TextField>(find.widgetWithText(TextField, 'Amount (DH)').last).controller!.text, localizedNumber(3000,'en'));
      await tapSave(t); // saves the income
      expect(key('save-transaction'), findsOneWidget, reason: 'back to the expense form, still open');
      expect((await rows(db, 'Income')).map((r) => r['amount']), [2000, 3000]);
      expect(await rows(db, 'Expense'), isEmpty);
      await tapSave(t); // now there is enough
      expect(key('month-short-dialog'), findsNothing);
      expect((await rows(db, 'Expense')).map((r) => r['amount']), [5000]);
      expect(key('save-transaction'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('the income gets the expense\'s date, so it counts in the same month', (t) async {
      final db = await guardDb();
      addTearDown(db.close);
      await pumpApp(t, db);
      await openNewForm(t);
      await typeAmount(t, '10');
      await pick(t, 'Groceries');
      await t.tap(key('transaction-date-yesterday'));
      await t.pumpAndSettle();
      await tapSave(t);
      await t.tap(key('month-short-add'));
      await t.pumpAndSettle();
      await tapSave(t);
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      expect((await rows(db, 'Income')).single['date'], dayKey(yesterday));
      await tapSave(t);
      expect((await rows(db, 'Expense')).single['date'], dayKey(yesterday));
    });

    testWidgets('money carried in from last month counts; the expense above it is blocked', (t) async {
      final db = await guardDb(settings: {cashCarryKey(thisMonth): '10000'});
      addTearDown(db.close);
      await pumpApp(t, db);
      await saveNewExpense(t, '100'); // exactly what is on hand
      expect(key('month-short-dialog'), findsNothing);
      expect((await rows(db, 'Expense')).map((r) => r['amount']), [10000]);
      await saveNewExpense(t, '1');
      expect(key('month-short-dialog'), findsOneWidget);
      expect((await rows(db, 'Expense')).length, 1);
    });

    testWidgets('spending and money moved to savings reduce what is on hand', (t) async {
      final db = await guardDb(transactions: [
        income(10000, id: 1),
        expense(3000, id: 2),
        {'id': 3, 'date': day(3), 'type': 'Savings out', 'category': 'Savings', 'amount': 2000},
      ]);
      addTearDown(db.close);
      await pumpApp(t, db);
      await saveNewExpense(t, '50.01'); // 50 DH left
      expect(key('month-short-dialog'), findsOneWidget);
      await t.tap(key('month-short-cancel'));
      await t.pumpAndSettle();
      await typeAmount(t, '50');
      await tapSave(t);
      expect((await rows(db, 'Expense')).map((r) => r['amount']), [3000, 5000]);
    });
  });

  group('allowed', () {
    testWidgets('enough money: saved as before, no dialog, exactly the available amount included', (t) async {
      final db = await guardDb(transactions: [income(10000, id: 1)]);
      addTearDown(db.close);
      await pumpApp(t, db);
      await saveNewExpense(t, '100');
      expect(key('month-short-dialog'), findsNothing);
      expect((await rows(db, 'Expense')).map((r) => r['amount']), [10000]);
    });

    testWidgets('unpaid bills, the saving plan and the buffer are not held back by the guard', (t) async {
      final db = await guardDb(
        transactions: [income(100000, id: 1)],
        bills: [
          {'code': 'RENT', 'name': 'Rent', 'due': day(28), 'amount': 90000, 'category': 'Housing'},
        ],
        budgets: [
          {'month': thisMonth, 'category': 'Savings goal', 'amount': 50000},
          {'month': thisMonth, 'category': 'Income plan', 'amount': 100000},
        ],
        settings: {'buffer': '30000'},
      );
      addTearDown(db.close);
      await pumpApp(t, db);
      // Safe to spend would be negative here, yet the person has 1 000 DH recorded and may spend 800.
      await saveNewExpense(t, '800');
      expect(key('month-short-dialog'), findsNothing);
      expect((await rows(db, 'Expense')).map((r) => r['amount']), [80000]);
    });

    testWidgets('income and savings moves are never guarded', (t) async {
      final db = await guardDb();
      addTearDown(db.close);
      await pumpApp(t, db);
      await openNewForm(t);
      await t.tap(find.widgetWithText(TextButton, 'Income'));
      await t.pumpAndSettle();
      await typeAmount(t, '200');
      await tapSave(t);
      expect((await rows(db, 'Income')).map((r) => r['amount']), [20000]);
      // Savings: more than the 200 DH recorded.
      await openNewForm(t);
      await t.tap(find.widgetWithText(TextButton, 'Savings'));
      await t.pumpAndSettle();
      await typeAmount(t, '500');
      await tapSave(t);
      expect(key('month-short-dialog'), findsNothing);
      expect((await rows(db, 'Savings out')).map((r) => r['amount']), [50000]);
    });

    testWidgets('a closed month keeps its own handling: no dialog, the store refuses with its usual message', (t) async {
      final db = await guardDb(closes: [
        {'month': thisMonth, 'entries_ok': 1, 'balance_ok': 1, 'extra': 0, 'opening_balance': 0},
      ]);
      addTearDown(db.close);
      await pumpApp(t, db);
      await saveNewExpense(t, '50');
      expect(key('month-short-dialog'), findsNothing);
      expect(await rows(db, 'Expense'), isEmpty);
      expect(find.textContaining('closed'), findsWidgets);
    });
  });

  group('edits', () {
    Future<void> openExisting(WidgetTester t, String description) async {
      await t.tap(find.text(description).first);
      await t.pumpAndSettle();
    }

    testWidgets('only the increase counts: a rise that fits is saved, one that does not is blocked', (t) async {
      // 50 DH income, a 30 DH expense: 20 DH left, so the expense can grow to 50 DH.
      final db = await guardDb(transactions: [income(5000, id: 1), expense(3000, id: 2, date: dayKey(DateTime.now()))]);
      addTearDown(db.close);
      await pumpApp(t, db);
      await openExisting(t, 'Lunch');
      await typeAmount(t, '60');
      await tapSave(t);
      expect(key('month-short-dialog'), findsOneWidget);
      // Money recorded without this expense is 50, the new amount 60, so 10 are missing.
      expect(inDialog('50,00 DH'), findsOneWidget);
      expect(inDialog('10,00 DH'), findsOneWidget);
      expect((await rows(db, 'Expense')).single['amount'], 3000);
      await t.tap(key('month-short-cancel'));
      await t.pumpAndSettle();
      await typeAmount(t, '50');
      await tapSave(t);
      expect(key('month-short-dialog'), findsNothing);
      expect((await rows(db, 'Expense')).single['amount'], 5000);
    });

    testWidgets('an edit that does not raise the amount is never blocked, even when the month is overdrawn', (t) async {
      final db = await guardDb(transactions: [income(1000, id: 1), expense(3000, id: 2, date: dayKey(DateTime.now()))]);
      addTearDown(db.close);
      await pumpApp(t, db);
      await openExisting(t, 'Lunch');
      await typeAmount(t, '25'); // lower
      await tapSave(t);
      expect(key('month-short-dialog'), findsNothing);
      expect((await rows(db, 'Expense')).single['amount'], 2500);
    });

    testWidgets('Add money from an edit asks for the missing part of the increase', (t) async {
      final db = await guardDb(transactions: [income(5000, id: 1), expense(3000, id: 2, date: dayKey(DateTime.now()))]);
      addTearDown(db.close);
      await pumpApp(t, db);
      await openExisting(t, 'Lunch');
      await typeAmount(t, '80'); // 30 DH missing
      await tapSave(t);
      await t.tap(key('month-short-add'));
      await t.pumpAndSettle();
      expect(t.widget<TextField>(find.widgetWithText(TextField, 'Amount (DH)').last).controller!.text, localizedNumber(3000,'en'));
      await tapSave(t);
      await tapSave(t);
      expect((await rows(db, 'Expense')).single['amount'], 8000);
      expect((await rows(db, 'Income')).map((r) => r['amount']), [5000, 3000]);
    });
  });

  group('bills', () {
    testWidgets('Pay on a bill follows the same rule', (t) async {
      final bill = {'code': 'RENT', 'name': 'Rent', 'due': dayKey(DateTime.now()), 'amount': 40000, 'category': 'Housing'};
      final db = await guardDb(transactions: [income(10000, id: 1)], bills: [bill]);
      addTearDown(db.close);
      await pumpApp(t, db);
      await t.tap(key('home-pay-bill'));
      await t.pumpAndSettle();
      await t.tap(key('bill-RENT'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Record payment'));
      await t.tap(find.text('Record payment'));
      await t.pumpAndSettle();
      expect(find.text('Record bill payment'), findsOneWidget);
      await tapSave(t); // 400 DH, only 100 DH recorded
      expect(key('month-short-dialog'), findsOneWidget);
      expect(inDialog('300,00 DH'), findsOneWidget, reason: 'missing amount');
      expect(await rows(db, 'Expense'), isEmpty);
      await t.tap(key('month-short-add'));
      await t.pumpAndSettle();
      expect(t.widget<TextField>(find.widgetWithText(TextField, 'Amount (DH)').last).controller!.text, localizedNumber(30000,'en'));
      await tapSave(t);
      await tapSave(t);
      final paid = await rows(db, 'Expense');
      expect(paid.single['amount'], 40000);
      expect(paid.single['bill_id'], 'RENT');
    });
  });

  group('quick add', () {
    String quick() => encodeQuickAdds([const QuickAdd('Coffee', 2000, 'Groceries', null)]);

    testWidgets('one tap is blocked without money, saved with it', (t) async {
      final db = await guardDb(settings: {quickAddKey: quick()});
      addTearDown(db.close);
      await pumpApp(t, db);
      await t.tap(key('quick-add-0'));
      await t.pumpAndSettle();
      expect(key('month-short-dialog'), findsOneWidget);
      expect(await rows(db, 'Expense'), isEmpty);
      await t.tap(key('month-short-cancel'));
      await t.pumpAndSettle();
      await db.insert('transactions', income(5000));
      await t.tap(key('quick-add-0'));
      await t.pumpAndSettle();
      expect(key('month-short-dialog'), findsNothing);
      expect((await rows(db, 'Expense')).map((r) => r['amount']), [2000]);
    });
  });

  group('with Cash and Bank on', () {
    String wallets() => jsonEncode(const WalletSetup(cash: 10000, bank: 0, afterId: 0, date: '2026-01-01').toJson());

    testWidgets('not enough money at all: only the new dialog, never the wallet one', (t) async {
      final db = await guardDb(settings: {walletSetupKey: wallets()});
      addTearDown(db.close);
      await pumpApp(t, db);
      await saveNewExpense(t, '50');
      expect(key('month-short-dialog'), findsOneWidget);
      expect(key('wallet-short-dialog'), findsNothing);
      expect(await rows(db, 'Expense'), isEmpty);
    });

    testWidgets('money exists but the chosen wallet is short: the wallet dialog keeps its job', (t) async {
      // 1 000 DH arrived in the bank; the cash wallet only holds the 100 DH typed at setup.
      final db = await guardDb(settings: {walletSetupKey: wallets()}, transactions: [income(100000, id: 1)..['account'] = 'Bank']);
      addTearDown(db.close);
      await pumpApp(t, db);
      await saveNewExpense(t, '300'); // paid from Cash by default
      expect(key('month-short-dialog'), findsNothing);
      expect(key('wallet-short-dialog'), findsOneWidget);
      expect(await rows(db, 'Expense'), isEmpty);
    });

    testWidgets('Add money puts the income in the wallet the expense is paid from, so no wallet question follows', (t) async {
      // Bank was used last; this expense is paid from Cash. Both wallets start empty.
      final db = await guardDb(settings: {
       walletSetupKey: jsonEncode(const WalletSetup(cash: 0, bank: 0, afterId: 0, date: '2026-01-01').toJson()),
       walletLastKey: 'Bank',
      });
      addTearDown(db.close);
      await pumpApp(t, db);
      await openNewForm(t);
      await typeAmount(t, '50');
      await pick(t, 'Groceries');
      await t.tap(key('wallet-Cash'));
      await t.pumpAndSettle();
      await tapSave(t);
      expect(key('month-short-dialog'), findsOneWidget);
      await t.tap(key('month-short-add'));
      await t.pumpAndSettle();
      await tapSave(t);
      expect((await rows(db, 'Income')).single['account'], 'Cash');
      await tapSave(t);
      expect(key('wallet-short-dialog'), findsNothing);
      expect(key('month-short-dialog'), findsNothing);
      expect((await rows(db, 'Expense')).single['account'], 'Cash');
    });

    testWidgets('enough money and a funded wallet: saved with its wallet', (t) async {
      final db = await guardDb(settings: {walletSetupKey: wallets()}, transactions: [income(100000, id: 1)..['account'] = 'Bank']);
      addTearDown(db.close);
      await pumpApp(t, db);
      await saveNewExpense(t, '80');
      expect(key('month-short-dialog'), findsNothing);
      expect(key('wallet-short-dialog'), findsNothing);
      expect((await rows(db, 'Expense')).single['account'], 'Cash');
    });
  });

  group('Home goes live', () {
    testWidgets('0,00 DH on a fresh install, the figure appears right after the first income', (t) async {
      final db = await guardDb();
      addTearDown(db.close);
      await pumpApp(t, db);
      String amount() => t.widget<Text>(key('home-safe-amount')).textSpan!.toPlainText();
      expect(amount(), '0,00 DH');
      await openNewForm(t);
      await t.tap(find.widgetWithText(TextButton, 'Income'));
      await t.pumpAndSettle();
      await typeAmount(t, '1200');
      await tapSave(t);
      expect(amount(), '1 200,00 DH', reason: 'no buffer is invented on a fresh install: the whole income is safe to spend');
    });
  });

  for (final language in ['fr', 'ar']) {
    testWidgets('the dialog fits at double text size and is translated ($language)', (t) async {
      final db = await guardDb();
      addTearDown(db.close);
      await pumpApp(t, db, language: language, size: const Size(360, 780));
      await openNewForm(t);
      await t.enterText(find.byType(TextField).first, '50');
      await t.pump();
      final tile = find.descendant(of: key('transaction-category-grid'), matching: find.byType(OutlinedButton)).first;
      await t.ensureVisible(tile);
      await t.pumpAndSettle();
      await t.tap(tile);
      await t.pumpAndSettle();
      // Text size doubles only now: the form itself is not under test, the dialog is.
      t.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpAndSettle();
      await tapSave(t);
      expect(key('month-short-dialog'), findsOneWidget);
      expect(find.text(language == 'fr' ? 'Pas assez d’argent' : 'المال غير كافٍ'), findsOneWidget);
      expect(find.text(language == 'fr' ? 'Ajouter de l’argent' : 'أضف مبلغًا'), findsOneWidget);
      expect(find.text('Not enough money'), findsNothing);
      expect(find.textContaining(language == 'fr' ? 'dépasse l’argent enregistré' : 'أكبر من المال المسجَّل'), findsOneWidget, reason: 'the body is translated too');
      expect(find.textContaining('more than the money recorded'), findsNothing);
      expect(inDialog(language == 'fr' ? 'Il manque' : 'الناقص'), findsOneWidget);
      expect(t.takeException(), isNull);
      // Both buttons are reachable without scrolling, even at double text size.
      for (final k in ['month-short-add', 'month-short-cancel']) {
       final rect = t.getRect(key(k));
       expect(rect.top, greaterThanOrEqualTo(0), reason: k);
       expect(rect.bottom, lessThanOrEqualTo(780), reason: k);
      }
      await t.tap(key('month-short-add'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }

  group('money for the month (Ledger)', () {
    test('available without unpaid bills, plan or buffer; an edited record is left out', () {
      final l = Ledger({
        'transactions': [
          {'id': 1, 'date': '2026-12-01', 'type': 'Income', 'category': 'Salary', 'amount': 100000},
          {'id': 2, 'date': '2026-12-02', 'type': 'Expense', 'category': 'Groceries', 'amount': 30000},
          {'id': 3, 'date': '2026-12-03', 'type': 'Savings out', 'category': 'Savings', 'amount': 10000},
          {'id': 4, 'date': '2026-11-03', 'type': 'Income', 'category': 'Salary', 'amount': 777777},
        ],
        'bills': [
          {'id': 1, 'code': 'RENT', 'name': 'Rent', 'due': '2026-12-28', 'amount': 90000},
        ],
        'budgets': [
          {'month': '2026-12', 'category': 'Savings goal', 'amount': 50000},
        ],
        'settings': [
          {'key': 'buffer', 'value': '30000'},
          {'key': cashCarryKey('2026-12'), 'value': '5000'},
        ],
      });
      expect(l.moneyAvailableFor('2026-12'), 100000 + 5000 - 30000 - 10000);
      expect(l.moneyAvailableFor('2026-12', excludingId: 2), 100000 + 5000 - 10000);
      expect(l.moneyAvailableFor('2026-12', excludingId: 1), 5000 - 30000 - 10000, reason: 'turning income into an expense');
      expect(l.moneyAvailableFor('2026-10'), 0);
    });
  });
}
