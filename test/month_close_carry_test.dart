import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/finance.dart';
import 'package:payday_local/ledger.dart';

Map<String,List<Map<String,Object?>>> data({bool closed=false,int? carry,bool novData=true})=>{
 'transactions':[if(novData){'date':'2026-11-03','type':'Income','category':'Salary','amount':1000000}],
 'budgets':[],
 'month_closes':[if(closed){'month':'2026-11','entries_ok':1,'balance_ok':1,'extra':200000}],
 'settings':[if(carry!=null){'key':cashCarryKey('2026-12'),'value':'$carry'}],
};

void main(){
 final dec1=DateTime(2026,12,1);
 test('Home stays on last month until it is closed',(){
  expect(Ledger(data()).activeMonth(dec1),'2026-11');
  expect(Ledger(data(closed:true)).activeMonth(dec1),'2026-12');
 });
 test('Home uses the phone month when last month has no records',(){
  expect(Ledger(data(novData:false)).activeMonth(dec1),'2026-12');
 });
 test('Cash kept at close is available next month',(){
  final l=Ledger(data(closed:true,carry:691534));
  expect(l.cashCarriedInto('2026-12'),691534);
  final b=MonthlyBalance(income:0,expenses:100000,savingsNet:0,reserveNet:0,unpaidBills:0,
   savingsGap:0,reserveHold:0,buffer:0,carriedIn:l.cashCarriedInto('2026-12'));
  expect(b.available,591534);
  expect(b.safe,591534);
 });
 test('A deficit carries in as a negative amount',(){
  final b=MonthlyBalance(income:500000,expenses:0,savingsNet:0,reserveNet:0,unpaidBills:0,
   savingsGap:0,reserveHold:0,buffer:0,carriedIn:-100000);
  expect(b.available,400000);
 });
}
