import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/db_encryption.dart';

void main() {
  test('recognises an unencrypted SQLite header only', () {
    final header = [...'SQLite format 3'.codeUnits, 0];
    expect(isPlainSqlite(header), isTrue);
    expect(isPlainSqlite([...header.sublist(0, 15), 1]), isFalse);
    expect(isPlainSqlite(List.filled(16, 0x5a)), isFalse);
    expect(isPlainSqlite([1, 2, 3]), isFalse);
  });

  test('a missing key is never replaced while an encrypted database exists', () async {
    final dir = await Directory.systemTemp.createTemp('payday-key');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/records.db';
    String? stored;
    Future<String> resolve() => resolveDatabaseKey(path,
        read: () async => stored, write: (key) async => stored = key);

    await File(path).writeAsBytes(List.filled(32, 0x5a));
    await expectLater(resolve(), throwsA(isA<DatabaseKeyLost>()));
    expect(stored, isNull);

    await File('$path.pre-encryption').writeAsBytes([1]);
    await setAsideDatabase(path);
    expect(await File(path).exists(), isFalse);
    expect(await File('$path.pre-encryption').exists(), isFalse);
    expect(dir.listSync().where((f) => f.path.contains('.unreadable-')), hasLength(2));
    expect(await resolve(), hasLength(64));
  });

  test('an unencrypted database can still receive its first key', () async {
    final dir = await Directory.systemTemp.createTemp('payday-key');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/records.db';
    await File(path).writeAsBytes([...'SQLite format 3'.codeUnits, 0]);
    String? stored;
    final key = await resolveDatabaseKey(path,
        read: () async => stored, write: (value) async => stored = value);
    expect(key, stored);
  });
}
