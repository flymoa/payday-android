import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:payday_local/offline_store.dart';

void main() {
  sqfliteFfiInit();
  late Database db;
  late OfflineStore store;
  final today = DateTime(2026, 11, 21);
  setUp(() async {
    db = await databaseFactoryFfiNoIsolate.openDatabase(inMemoryDatabasePath);
    await db.execute('CREATE TABLE transactions(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, type TEXT NOT NULL, category TEXT NOT NULL, description TEXT NOT NULL DEFAULT "", amount INTEGER NOT NULL, note TEXT NOT NULL DEFAULT "", bill_id TEXT NOT NULL DEFAULT "", account TEXT NOT NULL DEFAULT "Cash")');
    await db.execute('CREATE TABLE goals(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL UNIQUE, target INTEGER NOT NULL)');
    await db.execute('CREATE TABLE allocations(id INTEGER PRIMARY KEY AUTOINCREMENT, month TEXT NOT NULL, goal_id INTEGER NOT NULL, amount INTEGER NOT NULL)');
    await db.execute('CREATE TABLE month_closes(month TEXT PRIMARY KEY, entries_ok INTEGER NOT NULL DEFAULT 0, balance_ok INTEGER NOT NULL DEFAULT 0, extra INTEGER NOT NULL DEFAULT 0, opening_balance INTEGER NOT NULL DEFAULT 0)');
    await db.execute('CREATE TABLE reserves(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, target INTEGER NOT NULL, funded INTEGER NOT NULL DEFAULT 0, due TEXT NOT NULL, start_month TEXT NOT NULL)');
    await db.execute('CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT NOT NULL)');
    await OfflineStore.createReserveMovements(db);
    store = OfflineStore(database: db);
  });
  tearDown(() async => db.close());

  Future<int> goal(String name, int target, int funded) =>
      db.insert('reserves', {'name': name, 'target': target, 'funded': funded, 'due': '2027-02-17', 'start_month': '2026-09'});

  test('deleting an unfinished goal moves its money back to savings', () async {
    final id = await goal('Ramadan', 300000, 100000);
    await db.insert('reserve_movements', {'reserve_id': id, 'date': '2026-10-02', 'kind': 'add', 'amount': 50000});
    expect(await store.deleteReserveKeepingMoney(id, now: today), 150000);
    expect(await db.query('reserves'), isEmpty);
    expect(await db.query('reserve_movements'), isEmpty);
    final move = (await db.query('transactions')).single;
    expect(move['type'], 'Savings out');
    expect(move['amount'], 150000);
    expect(move['date'], '2026-11-21');
    expect(move['description'], 'Ramadan');
  });

  test('an empty goal is removed without a transfer', () async {
    final id = await goal('Aid', 200000, 0);
    expect(await store.deleteReserveKeepingMoney(id, now: today), 0);
    expect(await db.query('reserves'), isEmpty);
    expect(await db.query('transactions'), isEmpty);
  });

  test('a fully funded goal is removed without touching savings', () async {
    final id = await goal('School', 100000, 100000);
    expect(await store.deleteReserveKeepingMoney(id, now: today), 0);
    expect(await db.query('reserves'), isEmpty);
    expect(await db.query('transactions'), isEmpty);
  });

  test('a closed current month blocks the move and changes nothing', () async {
    await db.insert('month_closes', {'month': '2026-11', 'entries_ok': 1, 'balance_ok': 1});
    final id = await goal('Ramadan', 300000, 100000);
    await expectLater(store.deleteReserveKeepingMoney(id, now: today), throwsStateError);
    expect(await db.query('reserves'), hasLength(1));
  });

  group('old savings goals become goals with no due date', () {
    test('their allocated money is kept as the money already saved', () async {
      final holiday = await db.insert('goals', {'name': 'Holiday', 'target': 1500000});
      await db.insert('goals', {'name': 'Computer', 'target': 800000});
      await db.insert('allocations', {'month': '2026-09', 'goal_id': holiday, 'amount': 300000});
      await db.insert('allocations', {'month': '2026-10', 'goal_id': holiday, 'amount': 200000});
      await OfflineStore.mergeGoalsIntoReserves(db, now: today);
      final rows = await db.query('reserves', orderBy: 'id');
      expect(rows, hasLength(2));
      expect(rows[0]['name'], 'Holiday');
      expect(rows[0]['funded'], 500000);
      expect(rows[0]['target'], 1500000);
      expect(rows[0]['due'], '');
      expect(rows[0]['start_month'], '2026-11');
      expect(rows[1]['funded'], 0);
      expect(await db.query('goals'), isEmpty);
      expect(await db.query('allocations'), isEmpty);
    });

    test('a goal over-allocated past its target raises the target', () async {
      final id = await db.insert('goals', {'name': 'Car', 'target': 100000});
      await db.insert('allocations', {'month': '2026-09', 'goal_id': id, 'amount': 120000});
      await OfflineStore.mergeGoalsIntoReserves(db, now: today);
      expect((await db.query('reserves')).single['target'], 120000);
    });

    test('running it again changes nothing', () async {
      final id = await db.insert('goals', {'name': 'Car', 'target': 100000});
      await db.insert('allocations', {'month': '2026-09', 'goal_id': id, 'amount': 20000});
      await OfflineStore.mergeGoalsIntoReserves(db, now: today);
      await OfflineStore.mergeGoalsIntoReserves(db, now: today);
      expect(await db.query('reserves'), hasLength(1));
    });

    test('a goal without a due date is a valid backup row', () {
      expect(OfflineStore.validBackupRow('reserves', {'id': 1, 'name': 'Car', 'target': 100000, 'funded': 0, 'due': '', 'start_month': '2026-11'}), isTrue);
      expect(OfflineStore.validBackupRow('bills', {'due': ''}), isFalse);
    });
  });
}
