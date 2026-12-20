import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/finance.dart';
import 'package:payday_local/v3_logic.dart';
import 'package:payday_local/offline_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('split budget amounts use category allocations and aggregate repeated categories', () {
    expect(splitCategoryTotals([('Groceries', 6000), ('Transport', 4000)]),
      {'Groceries': 6000, 'Transport': 4000});
    expect(splitCategoryTotals([('Groceries', 2000), ('Transport', 4000), ('Groceries', 4000)]),
      {'Groceries': 6000, 'Transport': 4000});
  });

  sqfliteFfiInit();
  late Database db;
  late OfflineStore store;
  final date = dayKey(DateTime.now());
  const parts = [('Groceries', 15000), ('Transport', 10000), ('Other', 5000)];

  setUp(() async {
    db = await databaseFactoryFfiNoIsolate.openDatabase(inMemoryDatabasePath);
    await db.execute("CREATE TABLE transactions(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, type TEXT NOT NULL, category TEXT NOT NULL, description TEXT NOT NULL, amount INTEGER NOT NULL, note TEXT NOT NULL, bill_id TEXT NOT NULL, account TEXT NOT NULL DEFAULT 'Cash')");
    await db.execute('CREATE TABLE month_closes(month TEXT PRIMARY KEY, entries_ok INTEGER NOT NULL, balance_ok INTEGER NOT NULL)');
    store = OfflineStore(database: db);
  });
  tearDown(() async => db.close());

  Future<void> save({List<(String,int)> items = parts, int total = 30000, String? onDate, String? account = 'Bank'}) =>
      store.saveSplitExpense(date: onDate ?? date, parts: items, total: total,
          description: 'Receipt', note: 'Split', account: account);

  test('all split rows retain exact amounts, date, wallet and note', () async {
    await save();
    final rows = await db.query('transactions', orderBy: 'id');
    expect(rows.map((r) => r['amount']), [15000, 10000, 5000]);
    expect(rows.map((r) => r['category']), ['Groceries', 'Transport', 'Other']);
    expect(rows.every((r) => r['date'] == date && r['account'] == 'Bank' &&
        r['type'] == 'Expense' && r['note'] == 'Split' && r['description'] == 'Receipt' &&
        r['bill_id'] == ''), isTrue);
  });

  test('a failure on the last insert rolls back the entire receipt; retry adds only three rows', () async {
    await db.execute("CREATE TRIGGER fail_last BEFORE INSERT ON transactions WHEN NEW.category='Other' BEGIN SELECT RAISE(ABORT, 'simulated failure'); END");
    await expectLater(save(), throwsA(isA<DatabaseException>()));
    expect(await db.query('transactions'), isEmpty);
    await db.execute('DROP TRIGGER fail_last');
    await save();
    expect(await db.query('transactions'), hasLength(3));
  });

  test('mismatched total, invalid parts, invalid wallet and future dates change nothing', () async {
    await expectLater(save(total: 29999), throwsArgumentError);
    await expectLater(save(items: [('Groceries', 30000), ('Other', 0)]), throwsArgumentError);
    await expectLater(save(items: [('Groceries', 30000)]), throwsArgumentError);
    await expectLater(save(account: 'Unknown'), throwsArgumentError);
    await expectLater(save(onDate: dayKey(DateTime.now().add(const Duration(days: 2)))), throwsArgumentError);
    expect(await db.query('transactions'), isEmpty);
  });

  test('closed month rejects the whole split', () async {
    await db.insert('month_closes', {'month': date.substring(0, 7), 'entries_ok': 1, 'balance_ok': 1});
    await expectLater(save(), throwsStateError);
    expect(await db.query('transactions'), isEmpty);
  });

  test('null account retains the database default', () async {
    await save(account: null);
    expect((await db.query('transactions')).every((r) => r['account'] == 'Cash'), isTrue);
  });
}
