import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/add_button.dart';
import 'package:payday_local/main.dart';
import 'package:payday_local/offline_store.dart';

class _FormStore extends OfflineStore {
  _FormStore(this.fixture);
  final Map<String,List<RowData>> fixture;
  @override
  Future<Map<String,List<RowData>>> snapshot() async => fixture;
}

void main(){
 testWidgets('category taps keep the grid stable and stale splits cannot silently save as one category',(tester) async {
  await tester.binding.setSurfaceSize(const Size(390,844));
  addTearDown(()=>tester.binding.setSurfaceSize(null));
  final fixture=<String,List<RowData>>{
   'categories':[for(final name in ['Housing','Groceries','Transport','Health']){'name':name,'group_name':'Essential'}],
   'transactions':[],
  };
  await tester.pumpWidget(MaterialApp(home:FinanceScreen(store:_FormStore(fixture),initialData:Future.value(fixture))));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(PaydayAddButton));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('add-Expense')));await tester.pumpAndSettle();
  final amount=find.byType(TextField).first;
  await tester.enterText(amount,'100');
  await tester.pumpAndSettle();
  final grid=find.byKey(const ValueKey('transaction-category-grid'));
  Iterable<Key?> order()=>tester.widgetList<OutlinedButton>(find.descendant(of:grid,matching:find.byType(OutlinedButton))).map((w)=>w.key).toList();
  final before=order();
  final groceries=find.byKey(const ValueKey('transaction-category-Groceries'));
  await tester.ensureVisible(groceries);await tester.tap(groceries);await tester.pumpAndSettle();
  expect(order(),before);
  final split=find.byKey(const ValueKey('transaction-split'));
  await tester.ensureVisible(split);await tester.tap(split);await tester.pumpAndSettle();
  final first=find.byKey(const ValueKey('split-amount-0'));
  final second=find.byKey(const ValueKey('split-amount-1'));
  await tester.enterText(first,'60');await tester.pumpAndSettle();
  await tester.enterText(second,'40');await tester.pumpAndSettle();
  final done=find.byKey(const ValueKey('split-done'));
  await tester.tap(done);await tester.pumpAndSettle();
  expect(grid,findsNothing);
  expect(find.text('Remove split'),findsOneWidget);
  await tester.ensureVisible(amount);await tester.enterText(amount,'120');await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('save-transaction')));await tester.pumpAndSettle();
  expect(find.text('The amount changed. Split the expense again.'),findsWidgets);
  expect(find.text('Remove split'),findsOneWidget);
  expect(grid,findsNothing);
  expect(tester.takeException(),isNull);
 });
}
