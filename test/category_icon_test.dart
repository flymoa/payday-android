import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/category_icon.dart';
import 'package:payday_local/main.dart';
import 'package:payday_local/finance.dart';
void main(){
 const categories=['Housing','Utilities','Groceries','Transport','Health','Family','Eating out','Shopping','Subscriptions','Leisure','Debt payment','Other','Custom'];
 for(final brightness in Brightness.values){
  testWidgets('Home previews the priority categories and Budgets renders every category in ${brightness.name}',(tester)async{
   await tester.binding.setSurfaceSize(const Size(320,800));
   addTearDown(()=>tester.binding.setSurfaceSize(null));
   final month=monthKey(DateTime.now());
   final fixture=<String,List<RowData>>{
    'categories':[for(final c in categories){'name':c,'group_name':'Essential'}],
    'budgets':[for(final c in categories){'month':month,'category':c,'amount':10000}],
    'transactions':[
     {'id':1,'date':'$month-01','type':'Expense','category':'Custom','amount':12000},
     {'id':2,'date':'$month-01','type':'Expense','category':'Other','amount':11000},
     {'id':3,'date':'$month-01','type':'Expense','category':'Leisure','amount':10000},
    ],
   };
   await tester.pumpWidget(MaterialApp(theme:ThemeData(brightness:brightness),home:FinanceScreen(initialData:Future.value(fixture))));
   await tester.pumpAndSettle();
   // Home deliberately shows at most four budget rows, in attention order:
   // overspent first, then fully spent, then the original category order.
   Finder row(String c)=>find.byKey(ValueKey('home-category-$c'));
   final previewRows=find.byWidgetPredicate((w)=>w.key is ValueKey<String> &&
    (w.key as ValueKey<String>).value.startsWith('home-category-'));
   expect(tester.widgetList(previewRows).map((w)=>(w.key as ValueKey<String>).value),
    ['home-category-Other','home-category-Custom','home-category-Leisure','home-category-Housing']);
   for(final c in ['Other','Custom','Leisure','Housing']){
    expect(find.descendant(of:row(c),matching:find.byType(PaydayCategoryIcon)),findsOneWidget);
    await tester.ensureVisible(row(c));await tester.pumpAndSettle();
    expect(tester.takeException(),isNull,reason:c);
   }
   for(final c in categories.where((c)=>!['Other','Custom','Leisure','Housing'].contains(c))){
    expect(row(c),findsNothing,reason:'$c is accessible in Budgets, not the Home preview');
   }
   // The section action must reveal the full list, not leave categories hidden.
   final seeAll=find.widgetWithText(TextButton,'See all').first;
   await tester.ensureVisible(seeAll);await tester.pumpAndSettle();
   await tester.tap(seeAll);await tester.pumpAndSettle();
   expect(find.byType(PaydayCategoryIcon),findsNWidgets(categories.length+2));
   for(final c in categories){
    expect(find.descendant(of:row(c),matching:find.byType(PaydayCategoryIcon)),findsOneWidget);
    await tester.ensureVisible(row(c));await tester.pumpAndSettle();
    expect(tester.takeException(),isNull,reason:c);
   }
  });
 }
}
