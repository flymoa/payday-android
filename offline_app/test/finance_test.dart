import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/finance.dart';
void main() {
 test('balance explanation reconciles transfers and remaining commitments',(){
  const b=MonthlyBalance(income:100000,expenses:20000,savingsNet:10000,
   reserveNet:5000,unpaidBills:15000,savingsGap:10000,reserveHold:5000,buffer:2000);
  expect(b.available,65000);
  expect(b.safe,33000);
 });
 test('withdrawals add cash back and a shortfall stays visible',(){
  const b=MonthlyBalance(income:0,expenses:10000,savingsNet:-3000,
   reserveNet:-2000,unpaidBills:1000,savingsGap:0,reserveHold:0,buffer:2000);
  expect(b.available,-5000);
  expect(b.safe,-8000);
 });
 test('category budget colors use correct boundaries',(){
  expect(categoryBudgetStatus(0,10000),CategoryBudgetStatus.withinBudget);
  expect(categoryBudgetStatus(8499,10000),CategoryBudgetStatus.withinBudget);
  expect(categoryBudgetStatus(8500,10000),CategoryBudgetStatus.nearLimit);
  expect(categoryBudgetStatus(10000,10000),CategoryBudgetStatus.fullySpent);
  expect(categoryBudgetStatus(10001,10000),CategoryBudgetStatus.overBudget);
  expect(categoryBudgetStatus(2500,0),CategoryBudgetStatus.unbudgeted);
 });
 test('month keys include year', () {
  expect(monthKey(DateTime(2026,1,31)), '2026-01');
  expect(monthKey(DateTime(2027,1,1)), '2027-01');
 });
 test('partial payment reduces bill balance', () {
  expect(billOutstanding(250000,100000),150000);
  expect(billOutstanding(250000,300000),0);
 });
 test('bill payment prefill copies the bill and defaults to its full amount',(){
  final draft=prepareBillPayment(
   name:'October rent',category:'Housing',code:'B0123',
   billAmountCents:250000,alreadyPaidCents:0,
  );
  expect(draft.type,'Expense');
  expect(draft.category,'Housing');
  expect(draft.description,'October rent');
  expect(draft.billId,'B0123');
  expect(draft.amountCents,250000);
 });
 test('bill payment prefill uses only the unpaid remainder',(){
  final draft=prepareBillPayment(
   name:'Electricity',category:'Utilities',code:'B0124',
   billAmountCents:47000,alreadyPaidCents:20000,
  );
  expect(draft.amountCents,27000);
  final paid=prepareBillPayment(
   name:'Electricity',category:'Utilities',code:'B0124',
   billAmountCents:47000,alreadyPaidCents:47000,
  );
  expect(paid.amountCents,0);
 });
 test('goals do not create new savings',(){
  final pool=savingsPool(opening:10000,transferredOut:120000,transferredIn:20000,confirmedExtra:30000);
  expect(pool,140000);
  expect(availableAllocation(pool,40000),100000);
 });
 test('reserves spread target over due months',(){
  expect(monthlyReserveTopUp(240000,0,DateTime(2027,3,31),DateTime(2027,1)),80000);
 });
 test('monthly share is rounded up to 10 DH and the last month takes the rest',(){
  // 2 000 DH over Nov, Dec, Jan (due 1 Feb): 666,67 -> 670 DH.
  expect(monthlyReserveTopUp(200000,0,DateTime(2027,2,1),DateTime(2026,11)),67000);
  expect(monthlyReserveTopUp(200000,134000,DateTime(2027,2,1),DateTime(2027,1)),66000);
  expect(roundUpShare(66667),67000);expect(roundUpShare(67000),67000);expect(roundUpShare(0),0);
 });
 test('a due month with less than half left is not a saving month',(){
  expect(dueMonthCounts(DateTime(2027,2,1)),isFalse);
  expect(dueMonthCounts(DateTime(2027,2,15)),isTrue);
  expect(lastSavingMonth(DateTime(2027,2,1)),DateTime(2027,1));
  expect(lastSavingMonth(DateTime(2027,3,31)),DateTime(2027,3));
 });
 test('a date within 30 days never pulls the remainder from this month',(){
  final today=DateTime(2027,1,22);
  expect(reserveAdditionalHold(target:300000,fundedBeforeMonth:0,netContributedThisMonth:0,
   due:DateTime(2027,2,1),month:DateTime(2027,1),today:today),0);
  expect(reserveAdditionalHold(target:300000,fundedBeforeMonth:0,netContributedThisMonth:0,
   due:DateTime(2027,2,1),month:DateTime(2027,1)),300000);
 });
 test('reserve deposits reduce spendable money, not expense totals',(){
  expect(reserveBalance(opening:0,deposits:30000,withdrawals:0),30000);
  expect(reserveNetSetAside(deposits:30000,withdrawals:0),30000);
  expect(freeAfterPlan(
   income:200000,expenses:50000+reserveNetSetAside(deposits:30000,withdrawals:0),
   transferredOut:0,transferredIn:0,unpaidBills:0,savingsGap:0,
   reserves:0,buffer:0),120000);
 });
 test('reserve withdrawals restore spendable cash',(){
  expect(reserveBalance(opening:10000,deposits:30000,withdrawals:15000),25000);
  expect(reserveNetSetAside(deposits:30000,withdrawals:15000),15000);
 });
 test('reserve does not double-count paid and planned top-up',(){
  // Goal 1,200 MAD due in 4 months; deposit 200 MAD this month.
  expect(reserveAdditionalHold(
   target:120000,fundedBeforeMonth:0,netContributedThisMonth:20000,
   due:DateTime(2027,4,30),month:DateTime(2027,1)),10000);
  // Deposit plus remaining hold equals 300 MAD, not 500 MAD.
  expect(20000+reserveAdditionalHold(
   target:120000,fundedBeforeMonth:0,netContributedThisMonth:20000,
   due:DateTime(2027,4,30),month:DateTime(2027,1)),30000);
 });
 test('reserve next month target recalculates from funded balance',(){
  expect(reserveNextMonthTopUp(
   target:120000,currentlyFunded:30000,
   due:DateTime(2027,4,30),selectedMonth:DateTime(2027,1)),30000);
  expect(reserveNextMonthTopUp(
   target:120000,currentlyFunded:120000,
   due:DateTime(2027,4,30),selectedMonth:DateTime(2027,1)),0);
  expect(reserveNextMonthTopUp(
   target:120000,currentlyFunded:30000,
   due:DateTime(2027,1),selectedMonth:DateTime(2027,1)),0);
 });
 test('cash calculation holds bills, savings and buffer',(){
  expect(freeAfterPlan(income:1000000,expenses:300000,transferredOut:100000,transferredIn:0,unpaidBills:200000,savingsGap:50000,reserves:30000,buffer:20000),300000);
 });
}


