import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/finance.dart';
import 'package:payday_local/main.dart';

void main(){
 for(final brightness in Brightness.values){
  testWidgets('both balance explanations work on a narrow ${brightness.name} phone',(tester)async{
   await tester.binding.setSurfaceSize(const Size(320,800));
   addTearDown(()=>tester.binding.setSurfaceSize(null));
   final month=monthKey(DateTime.now());
   final fixture=<String,List<RowData>>{
    'transactions':[
     {'type':'Income','date':'$month-01','amount':100000},
     {'type':'Expense','date':'$month-02','amount':20000},
     {'type':'Income','date':'2020-01-01','amount':999999},
    ],
    // A 200 DH cash buffer, typed by the person: a fresh install no longer starts with one.
    'settings':[{'key':'buffer','value':'20000'}],
   };
   await tester.pumpWidget(MaterialApp(theme:ThemeData(brightness:brightness),
    home:FinanceScreen(initialData:Future.value(fixture))));
   await tester.pumpAndSettle();
   // The Home card opens the full explanation: available money, then what is held back.
   await tester.tap(find.text('Safe to spend'));
   await tester.pumpAndSettle();
   expect(find.text('Income received'),findsOneWidget);
   expect(find.text('+ 1\u00a0000,00 DH'),findsOneWidget);
   expect(find.descendant(of:find.byType(BottomSheet),matching:find.text('800,00 DH')),findsOneWidget);
   expect(find.text('Cash buffer'),findsOneWidget);
   expect(find.descendant(of:find.byType(BottomSheet),matching:find.text('600,00 DH')),findsOneWidget);
   expect(find.textContaining('Category budgets are spending limits'),findsOneWidget);
   expect(tester.takeException(),isNull);
  });
 }
}

