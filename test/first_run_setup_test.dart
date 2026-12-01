import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/app_preferences.dart';
import 'package:payday_local/first_run_setup.dart';
import 'package:payday_local/ledger.dart';
import 'package:payday_local/main.dart';
import 'package:payday_local/offline_store.dart';
import 'package:payday_local/pay_cycle.dart';
import 'package:payday_local/wallets.dart';
import 'package:payday_local/translations.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class SetupStore extends OfflineStore {
  SetupStore(Database d) : super(database: d);
  @override
  Future<void> close() async {}
}

final today = DateTime(2026, 12, 10);

Future<Database> openDb() async {
  final db = await databaseFactoryFfiNoIsolate.openDatabase(inMemoryDatabasePath);
  for (final sql in [
    'CREATE TABLE transactions(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, type TEXT NOT NULL, category TEXT NOT NULL, description TEXT NOT NULL DEFAULT "", amount INTEGER NOT NULL, note TEXT NOT NULL DEFAULT "", bill_id TEXT NOT NULL DEFAULT "", account TEXT NOT NULL DEFAULT "Cash")',
    'CREATE TABLE budgets(month TEXT NOT NULL, category TEXT NOT NULL, amount INTEGER NOT NULL, PRIMARY KEY(month, category))',
    'CREATE TABLE bills(id INTEGER PRIMARY KEY AUTOINCREMENT, code TEXT NOT NULL, name TEXT NOT NULL, due TEXT NOT NULL, amount INTEGER NOT NULL, category TEXT NOT NULL, note TEXT NOT NULL DEFAULT "", repeat_monthly INTEGER NOT NULL DEFAULT 0)',
    'CREATE TABLE reserves(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, target INTEGER NOT NULL, funded INTEGER NOT NULL DEFAULT 0, due TEXT NOT NULL, start_month TEXT NOT NULL)',
    'CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  ]) {
    await db.execute(sql);
  }
  return db;
}

Future<Map<String, List<Map<String, Object?>>>> dump(Database db) async =>
    {for (final t in ['transactions', 'budgets', 'bills', 'reserves', 'settings']) t: await db.query(t)};

Future<String?> setting(Database db, String key) async =>
    (await db.query('settings', where: 'key=?', whereArgs: [key])).firstOrNull?['value']?.toString();

class Host extends StatefulWidget {
  const Host({super.key, required this.language, required this.onFinish, this.brightness = Brightness.light});
  final String language;
  final Brightness brightness;
  final void Function(FirstRunSetup) onFinish;
  @override
  State<Host> createState() => HostState();
}

class HostState extends State<Host> {
  late AppPreferences prefs = AppPreferences(language: widget.language);
  @override
  Widget build(BuildContext context) => MaterialApp(
        locale: Locale(prefs.language),
        supportedLocales: const [Locale('en'), Locale('fr'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(brightness: widget.brightness),
        home: WelcomeFlow(
            preferences: prefs,
            today: today,
            onPreferences: (p) async => setState(() => prefs = p),
            onFinish: (s) async => widget.onFinish(s),
            onRestore: () async {}),
      );
}

Finder key(String k) => find.byKey(ValueKey(k));

Future<void> tapKey(WidgetTester t, String k) async {
  await t.ensureVisible(key(k));
  await t.tap(key(k));
  await t.pumpAndSettle();
}

Future<void> type(WidgetTester t, String k, String text) async {
  await t.ensureVisible(key(k));
  await t.enterText(key(k), text);
  await t.pump();
}

Future<void> next(WidgetTester t) => tapKey(t, 'welcome-next');

/// Fills every step the way a careful new user would and stops on the summary.
Future<void> fillEverything(WidgetTester t) async {
  await tapKey(t, 'welcome-start');
  await next(t); // language
  await type(t, 'welcome-income', '10000');
  await tapKey(t, 'welcome-salary-arrived');
  expect(key('welcome-salary-date'), findsOneWidget);
  await next(t);
  await tapKey(t, 'welcome-payday-25');
  await tapKey(t, 'welcome-weekend-after');
  await next(t);
  await type(t, 'welcome-saving', '2000');
  await type(t, 'welcome-goal-name', 'Aïd sheep');
  await type(t, 'welcome-goal-target', '3000');
  await next(t);
  await type(t, 'welcome-cash', '500');
  await type(t, 'welcome-bank', '1500,50');
  await type(t, 'welcome-buffer', '300');
  await type(t, 'welcome-savings', '1000');
  await next(t);
  for (final code in ['RENT', 'POWER', 'PHONE', 'NET']) {
    await tapKey(t, 'welcome-bill-$code');
  }
  await type(t, 'welcome-bill-amount-RENT', '3000');
  await type(t, 'welcome-bill-amount-POWER', '250');
  await type(t, 'welcome-bill-amount-PHONE', '99');
  await type(t, 'welcome-bill-amount-NET', '200');
  await type(t, 'welcome-bill-day-POWER', '12');
  await next(t);
}

void main() {
  sqfliteFfiInit();

  group('fresh install detection', () {
    final seeded = [for (final g in seededGoals.entries) {'id': 1, 'name': g.key, 'target': g.value, 'funded': 0, 'due': '', 'start_month': '2026-12'}];
    test('the untouched starter goals do not count as the person\'s data', () {
      expect(looksFreshInstall({'reserves': seeded, 'settings': []}), isTrue);
      expect(looksFreshInstall({}), isTrue);
    });
    test('real records, edited goals or an earlier welcome mean it is not a fresh install', () {
      expect(looksFreshInstall({'reserves': seeded, 'budgets': [{'month': '2026-12', 'category': 'Income plan', 'amount': 1}]}), isFalse);
      expect(looksFreshInstall({'reserves': [...seeded, {'name': 'Mine', 'target': 5000, 'funded': 0, 'due': '', 'start_month': '2026-12'}]}), isFalse);
      expect(looksFreshInstall({'reserves': [{...seeded.first, 'funded': 100}]}), isFalse);
      expect(looksFreshInstall({'reserves': seeded, 'settings': [{'key': 'onboarding_done', 'value': '1'}]}), isFalse);
    });
  });

  group('plan rules', () {
    test('saving needs an income and cannot exceed it', () {
      expect(const FirstRunSetup(monthlySaving: 100000).check(), contains('income first'));
      expect(const FirstRunSetup(income: 1000000, monthlySaving: 1000001).check(), isNotNull);
      expect(const FirstRunSetup(income: 1000000, monthlySaving: 1000000).check(), isNull);
    });
    test('amounts, goal and bills are validated', () {
      expect(const FirstRunSetup(income: -5).check(), isNotNull);
      expect(const FirstRunSetup(goalName: 'Eid').check(), isNotNull);
      expect(const FirstRunSetup(goalTarget: 5000).check(), isNotNull);
      expect(const FirstRunSetup(cash: -1).check(), isNotNull);
      expect(const FirstRunSetup(bills: [SetupBill(code: 'A', name: 'Rent', category: 'Housing', amount: 100, day: 32)]).check(), isNotNull);
      expect(const FirstRunSetup(bills: [SetupBill(code: 'A', name: 'Rent', category: 'Housing', amount: 100, day: 31)]).check(), isNull);
      expect(const FirstRunSetup().isEmpty, isTrue);
    });
    test('safe to spend uses the Home formula with the bills due this month once the salary arrived', () {
      const plan = FirstRunSetup(income: 1000000, salaryReceived: true, monthlySaving: 200000, buffer: 30000, bills: [
        SetupBill(code: 'A', name: 'Rent', category: 'Housing', amount: 300000, day: 20),
        SetupBill(code: 'B', name: 'Phone', category: 'Utilities', amount: 9900, day: 2), // already past: next month
      ]);
      expect(plan.safeToSpend(today), 1000000 - 200000 - 300000 - 30000);
      expect(const FirstRunSetup().safeToSpend(today), isNull);
      // No buffer typed: nothing is held back for one (the default buffer is 0).
      expect(const FirstRunSetup(income: 500000, salaryReceived: true).safeToSpend(today), 500000);
    });
    test('no figure either when the salary is not higher than the bills due this month: Home keeps showing 0', () {
      const plan = FirstRunSetup(income: 300000, salaryReceived: true, bills: [
        SetupBill(code: 'A', name: 'Rent', category: 'Housing', amount: 300000, day: 20),
      ]);
      expect(plan.safeToSpend(today), isNull);
    });
    test('no figure while the salary has not arrived: Home shows 0 until it does, so the summary shows none', () {
      const waiting = FirstRunSetup(income: 1000000, monthlySaving: 200000, buffer: 30000);
      expect(waiting.salaryReceived, isFalse);
      expect(waiting.safeToSpend(today), isNull);
      expect(const FirstRunSetup(salaryReceived: true).safeToSpend(today), isNull, reason: 'a salary needs an amount');
    });
    test('the default buffer is zero, in the wizard and on a freshly created database', () {
      expect(defaultBufferCents, 0);
      // onCreate seeds exactly these settings (existing databases are not migrated).
      expect(OfflineStore.freshInstallSettings['buffer'], '0');
      expect(Ledger({'settings': [for (final e in OfflineStore.freshInstallSettings.entries) {'key': e.key, 'value': e.value}]}).buffer(), 0);
    });
    test('bill due dates stay inside short months', () {
      const b = SetupBill(code: 'A', name: 'Rent', category: 'Housing', amount: 100, day: 31);
      expect(b.dueFrom(DateTime(2027, 2, 10)), DateTime(2027, 2, 28));
      expect(b.dueFrom(DateTime(2027, 2, 28)), DateTime(2027, 2, 28));
      expect(const SetupBill(code: 'A', name: 'Rent', category: 'Housing', amount: 100, day: 5).dueFrom(DateTime(2026, 12, 10)), DateTime(2027, 1, 5));
    });
    test('every wizard message has a French and an Arabic translation', () {
      for (final m in setupMessages) {
        expect(paydayTranslations.containsKey(m), isTrue, reason: m);
      }
    });
  });

  group('store', () {
    test('writes the whole plan once, then the setup-done flag', () async {
      final db = await openDb();
      addTearDown(db.close);
      const plan = FirstRunSetup(
        income: 1000000,
        payday: PaydayRule(day: 25, weekend: WeekendRule.after),
        monthlySaving: 200000,
        goalName: 'Aïd sheep',
        goalTarget: 300000,
        cash: 50000,
        bank: 150050,
        buffer: 30000,
        openingSavings: 100000,
        bills: [SetupBill(code: 'RENT', name: 'Loyer', category: 'Housing', amount: 300000, day: 20)],
      );
      await SetupStore(db).applyFirstRunSetup(plan, now: today);
      expect(await db.query('budgets', orderBy: 'category'), [
        {'month': '2026-12', 'category': 'Income plan', 'amount': 1000000},
        {'month': '2026-12', 'category': 'Savings goal', 'amount': 200000},
      ]);
      final goal = (await db.query('reserves')).single;
      expect([goal['name'], goal['target'], goal['funded'], goal['due'], goal['start_month']], ['Aïd sheep', 300000, 0, '', '2026-12']);
      expect(await setting(db, PaydayRule.dayKey), '25');
      expect(await setting(db, PaydayRule.weekendKey), 'after');
      expect(await setting(db, 'wallet_setup'), allOf(contains('"cash":50000'), contains('"bank":150050')));
      expect(await setting(db, 'buffer'), '30000');
      expect(await setting(db, 'opening_savings'), '100000');
      final bill = (await db.query('bills')).single;
      expect([bill['code'], bill['name'], bill['due'], bill['amount'], bill['category'], bill['repeat_monthly']], ['RENT', 'Loyer', '2026-12-20', 300000, 'Housing', 1]);
      expect(await setting(db, 'onboarding_done'), '1');
    });

    test('an empty plan writes only the setup-done flag', () async {
      final db = await openDb();
      addTearDown(db.close);
      final before = await dump(db);
      await SetupStore(db).applyFirstRunSetup(const FirstRunSetup(), now: today);
      final after = await dump(db);
      for (final t in ['transactions', 'budgets', 'bills', 'reserves']) {
        expect(after[t], before[t], reason: t);
      }
      expect(after['settings'], [{'key': 'onboarding_done', 'value': '1'}]);
    });

    test('an invalid plan writes nothing, and a failure rolls everything back', () async {
      final db = await openDb();
      addTearDown(db.close);
      final store = SetupStore(db);
      await expectLater(store.applyFirstRunSetup(const FirstRunSetup(income: 100000, monthlySaving: 200000), now: today), throwsArgumentError);
      expect((await dump(db)).values.expand((r) => r), isEmpty);
      // A failing bill write must take the income row back with it.
      await db.execute('DROP TABLE bills');
      await expectLater(
          store.applyFirstRunSetup(const FirstRunSetup(income: 100000, bills: [SetupBill(code: 'A', name: 'Rent', category: 'Housing', amount: 100, day: 1)]), now: today),
          throwsA(anything));
      expect(await db.query('budgets'), isEmpty);
      expect(await setting(db, 'onboarding_done'), isNull);
    });

    test('a salary that already arrived is logged once as Income, and not when the switch is off', () async {
      final db = await openDb();
      addTearDown(db.close);
      await SetupStore(db).applyFirstRunSetup(const FirstRunSetup(income: 900000, salaryReceived: true), now: today);
      final tx = (await db.query('transactions')).single;
      expect([tx['date'], tx['type'], tx['category'], tx['description'], tx['amount'], tx['note'], tx['bill_id']],
          ['2026-12-10', 'Income', 'Salary', 'Salary', 900000, 'Added during setup', '']);
      await db.delete('transactions');
      await SetupStore(db).applyFirstRunSetup(const FirstRunSetup(income: 900000), now: today);
      expect(await db.query('transactions'), isEmpty);
      // Without an income there is nothing to log.
      await SetupStore(db).applyFirstRunSetup(const FirstRunSetup(salaryReceived: true), now: today);
      expect(await db.query('transactions'), isEmpty);
    });

    test('the salary is logged on the chosen day, and on today by default', () async {
      final db = await openDb();
      addTearDown(db.close);
      final store = SetupStore(db);
      await store.applyFirstRunSetup(FirstRunSetup(income: 900000, salaryReceived: true, salaryDate: DateTime(2026, 12, 2)), now: DateTime(2026, 12, 15));
      final tx = (await db.query('transactions')).single;
      expect([tx['date'], tx['type'], tx['category'], tx['description'], tx['amount'], tx['note']],
          ['2026-12-02', 'Income', 'Salary', 'Salary', 900000, 'Added during setup']);
      await db.delete('transactions');
      await store.applyFirstRunSetup(const FirstRunSetup(income: 900000, salaryReceived: true), now: DateTime(2026, 12, 15));
      expect((await db.query('transactions')).single['date'], '2026-12-15');
    });

    test('a salary date in the future or in an earlier month is refused and writes nothing', () async {
      final db = await openDb();
      addTearDown(db.close);
      final now = DateTime(2026, 12, 15);
      expect(FirstRunSetup(income: 1, salaryReceived: true, salaryDate: DateTime(2026, 12, 16)).check(today: now), isNotNull);
      expect(FirstRunSetup(income: 1, salaryReceived: true, salaryDate: DateTime(2026, 11, 30)).check(today: now), isNotNull);
      expect(FirstRunSetup(income: 1, salaryReceived: true, salaryDate: DateTime(2026, 12, 1)).check(today: now), isNull);
      expect(FirstRunSetup(income: 1, salaryReceived: true, salaryDate: DateTime(2026, 12, 15, 18)).check(today: now), isNull);
      await expectLater(
          SetupStore(db).applyFirstRunSetup(FirstRunSetup(income: 900000, salaryReceived: true, salaryDate: DateTime(2026, 11, 30)), now: now),
          throwsArgumentError);
      expect((await dump(db)).values.expand((r) => r), isEmpty);
    });

    test('the logged salary does not distort the typed Cash and Bank balances', () async {
      final db = await openDb();
      addTearDown(db.close);
      const plan = FirstRunSetup(income: 900000, salaryReceived: true, cash: 50000, bank: 300000);
      await SetupStore(db).applyFirstRunSetup(plan, now: today);
      final setup = WalletSetup.decode(await setting(db, 'wallet_setup'))!;
      final id = (await db.query('transactions')).single['id'] as int;
      expect(setup.afterId, id, reason: 'the salary is at or before the wallet start, so it is ignored');
      final rows = await db.query('transactions');
      final b = walletBalances(setup, [for (final r in rows) Map<String, Object?>.of(r)], const []);
      expect([b['Cash'], b['Bank']], [50000, 300000]);
    });

    test('wallets stay off when both balances are zero, and bill codes never collide', () async {
      final db = await openDb();
      addTearDown(db.close);
      await db.insert('bills', {'code': 'RENT', 'name': 'Old', 'due': '2026-11-01', 'amount': 1, 'category': 'Housing', 'note': '', 'repeat_monthly': 0});
      await SetupStore(db).applyFirstRunSetup(
          const FirstRunSetup(cash: 0, bank: 0, bills: [SetupBill(code: 'RENT', name: 'Rent', category: 'Housing', amount: 500, day: 1)]),
          now: today);
      expect(await setting(db, 'wallet_setup'), isNull);
      expect((await db.query('bills', orderBy: 'id')).map((b) => b['code']), ['RENT', 'RENT2']);
    });
  });

  group('wizard', () {
    testWidgets('walks every question, builds the plan and saves it', (t) async {
      FirstRunSetup? done;
      await t.pumpWidget(Host(language: 'en', onFinish: (s) => done = s));
      await fillEverything(t);
      expect(key('welcome-safe'), findsOneWidget);
      expect(find.textContaining('received on 10 Dec'), findsOneWidget);
      expect(find.textContaining('7 450,00'), findsWidgets); // 10 000 - 2 000 saving - 250 power bill (due the 12th) - 300 buffer
      await tapKey(t, 'welcome-finish');
      final plan = done!;
      expect(plan.check(), isNull);
      expect(plan.salaryReceived, isTrue);
      expect([plan.income, plan.monthlySaving, plan.goalName, plan.goalTarget], [1000000, 200000, 'Aïd sheep', 300000]);
      expect(plan.payday, const PaydayRule(day: 25, weekend: WeekendRule.after));
      expect([plan.cash, plan.bank, plan.buffer, plan.openingSavings], [50000, 150050, 30000, 100000]);
      expect(plan.bills.map((b) => (b.code, b.amount, b.day, b.category)), [
        ('RENT', 300000, 1, 'Housing'),
        ('POWER', 25000, 12, 'Utilities'),
        ('PHONE', 9900, 5, 'Utilities'),
        ('NET', 20000, 5, 'Utilities'),
      ]);
      final db = await openDb();
      addTearDown(db.close);
      await SetupStore(db).applyFirstRunSetup(plan, now: today);
      expect((await db.query('bills')).length, 4);
      expect(await setting(db, 'onboarding_done'), '1');
      expect(t.takeException(), isNull);
    });

    testWidgets('the salary date row appears with the switch, and a picked day reaches the summary and the plan', (t) async {
      FirstRunSetup? done;
      await t.pumpWidget(Host(language: 'en', onFinish: (s) => done = s));
      await tapKey(t, 'welcome-start');
      await next(t);
      await type(t, 'welcome-income', '10000');
      expect(key('welcome-salary-date'), findsNothing);
      await tapKey(t, 'welcome-salary-arrived');
      expect(key('welcome-salary-date'), findsOneWidget);
      expect(find.text('10 Dec'), findsOneWidget);
      await tapKey(t, 'welcome-salary-date');
      await t.tap(find.text('3'));
      await t.pumpAndSettle();
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      expect(find.text('3 Dec'), findsOneWidget);
      await next(t);
      for (var i = 0; i < 4; i++) {
        await tapKey(t, 'welcome-skip');
      }
      expect(find.textContaining('received on 3 Dec'), findsOneWidget);
      await tapKey(t, 'welcome-finish');
      expect(done!.salaryDate, DateTime(2026, 12, 3));
      expect(done!.check(today: today), isNull);
    });

    testWidgets('the Safe to spend card is hidden unless the salary already arrived, and no buffer is invented', (t) async {
      FirstRunSetup? done;
      await t.pumpWidget(Host(language: 'en', onFinish: (s) => done = s));
      await tapKey(t, 'welcome-start');
      await next(t);
      await type(t, 'welcome-income', '10000');
      await next(t);
      for (var i = 0; i < 4; i++) {
        await tapKey(t, 'welcome-skip');
      }
      expect(find.text('Monthly income'), findsOneWidget, reason: 'the rest of the summary stays');
      expect(key('welcome-safe'), findsNothing);
      expect(find.text('Safe to spend this month'), findsNothing);
      await tapKey(t, 'welcome-finish');
      expect(done!.salaryReceived, isFalse);
      expect(done!.buffer, isNull, reason: 'a buffer is only applied when the person typed one');
    });

    testWidgets('skipping every optional step builds an empty plan', (t) async {
      FirstRunSetup? done;
      await t.pumpWidget(Host(language: 'en', onFinish: (s) => done = s));
      await tapKey(t, 'welcome-start');
      await next(t);
      for (var i = 0; i < 5; i++) {
        await tapKey(t, 'welcome-skip');
      }
      expect(find.textContaining('Nothing set yet'), findsOneWidget);
      expect(key('welcome-safe'), findsNothing);
      await tapKey(t, 'welcome-finish');
      expect(done!.isEmpty, isTrue);
    });

    testWidgets('Next on an empty optional step also leaves it out', (t) async {
      FirstRunSetup? done;
      await t.pumpWidget(Host(language: 'en', onFinish: (s) => done = s));
      await tapKey(t, 'welcome-start');
      for (var i = 0; i < 6; i++) {
        await next(t);
      }
      await tapKey(t, 'welcome-finish');
      // The payday step has a default (28th, Friday before) the person accepted with Next.
      expect(done!.payday, const PaydayRule());
      expect(done!.income, isNull);
      expect(done!.bills, isEmpty);
    });

    testWidgets('a saving above the income, and a bad amount, stop on the step with a message', (t) async {
      await t.pumpWidget(Host(language: 'en', onFinish: (_) {}));
      await tapKey(t, 'welcome-start');
      await next(t);
      await type(t, 'welcome-income', '1000');
      await next(t);
      await next(t);
      await type(t, 'welcome-saving', '1500');
      await next(t);
      expect(key('welcome-error'), findsOneWidget);
      expect(key('welcome-saving'), findsOneWidget);
      await type(t, 'welcome-saving', '-5');
      await next(t);
      expect(key('welcome-error'), findsOneWidget);
      await type(t, 'welcome-saving', '250');
      await t.pump();
      expect(find.text('25% of your income'), findsOneWidget);
      await next(t);
      expect(key('welcome-cash'), findsOneWidget);
      // A half-filled goal is refused too.
      await tapKey(t, 'welcome-back');
      await type(t, 'welcome-goal-name', 'Eid');
      await next(t);
      expect(key('welcome-error'), findsOneWidget);
    });

    testWidgets('Back and the system back button walk the steps in reverse', (t) async {
      await t.pumpWidget(Host(language: 'en', onFinish: (_) {}));
      await tapKey(t, 'welcome-start');
      await next(t);
      await next(t);
      expect(key('welcome-payday-1'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(key('welcome-income'), findsOneWidget);
      await tapKey(t, 'welcome-back');
      expect(key('welcome-MAD'), findsOneWidget);
      await tapKey(t, 'welcome-back');
      expect(key('welcome-start'), findsOneWidget);
    });

    testWidgets('the language chosen on the welcome page carries into the wizard, which has no language choice', (t) async {
      await t.pumpWidget(Host(language: 'en', onFinish: (_) {}));
      await tapKey(t, 'welcome-fr');
      await tapKey(t, 'welcome-start');
      expect(key('welcome-en'), findsNothing);
      expect(key('welcome-fr'), findsNothing);
      expect(key('welcome-ar'), findsNothing);
      expect(find.text('Suivant'), findsOneWidget);
      expect(find.text('Étape 1 sur 7'), findsOneWidget);
      await tapKey(t, 'welcome-EUR');
    });

    for (final brightness in Brightness.values) {
      for (final language in ['en', 'fr', 'ar']) {
        testWidgets('every step fits at double text size on a small phone ($language, ${brightness.name})', (t) async {
          await t.binding.setSurfaceSize(const Size(360, 780));
          t.platformDispatcher.textScaleFactorTestValue = 2.0;
          addTearDown(() {
            t.binding.setSurfaceSize(null);
            t.platformDispatcher.clearTextScaleFactorTestValue();
          });
          final problems = <String>[];
          final previous = FlutterError.onError;
          FlutterError.onError = (d) => problems.add('${d.exceptionAsString().split('\n').first} ${RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch(d.toString())?.group(0) ?? ''}');
          addTearDown(() => FlutterError.onError = previous);
          await t.pumpWidget(Host(language: language, brightness: brightness, onFinish: (_) {}));
          await t.pumpAndSettle();
          await fillEverything(t);
          expect(key('welcome-safe'), findsOneWidget);
          await tapKey(t, 'welcome-back');
          expect(key('welcome-bill-amount-RENT'), findsOneWidget);
          FlutterError.onError = previous;
          expect(problems, isEmpty, reason: problems.join('\n'));
          expect(t.takeException(), isNull);
        });
      }
    }
  });
}
