import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/transaction_categories.dart';
void main(){
 const configured=['Groceries','Housing','Salary','Savings'];
 const history=[
  {'type':'Income','category':'Salary'},
  {'type':'Income','category':'Consulting'},
  {'type':'Expense','category':'Pharmacy'},
  {'type':'Expense','category':'Salary'},
  {'type':'Savings in','category':'Savings'},
  {'type':'Income','category':'Groceries'},
 ];
 test('each transaction group shows relevant categories',(){
  final income=transactionCategories(type:'Income',configured:configured,history:history);
  expect(income,containsAll(['Salary','Consulting','Freelance']));expect(income, isNot(contains('Groceries')));expect(income,isNot(contains('Housing')));
  final expense=transactionCategories(type:'Expense',configured:configured,history:history);
  expect(expense,containsAll(['Groceries','Housing','Pharmacy']));expect(expense,isNot(contains('Salary')));expect(expense,isNot(contains('Savings')));
  final savings=transactionCategories(type:'Savings out',configured:configured,history:history);
  expect(savings,['Savings']);
 });
 test('editing a legacy record retains its category without rewriting it',(){
  final values=transactionCategories(type:'Income',configured:configured,history:history,existingCategory:'Housing');
  expect(values,contains('Housing'));
 });
 test('empty expense configuration still has an expense category',(){
  expect(transactionCategories(type:'Expense',configured:[],history:[]),['Groceries']);
 });
 test('category ordering is stable and ignores unavailable anchors',(){
  const choices=['Housing','Groceries','Transport','Health'];
  expect(orderedTransactionCategories(choices,anchor:'Transport'),['Transport','Housing','Groceries','Health']);
  expect(orderedTransactionCategories(choices,anchor:'Removed'),choices);
  expect(orderedTransactionCategories(choices),choices);
  expect(orderedTransactionCategories(['Housing','Housing','Groceries'],anchor:'Housing'),['Housing','Groceries']);
 });
 test('category layout adapts to narrower screens and larger text',(){
  expect(transactionCategoryColumns(360,1),4);
  expect(transactionCategoryColumns(284,1),3);
  expect(transactionCategoryColumns(360,1.25),3);
  expect(transactionCategoryColumns(360,1.5),2);
  expect(transactionCategoryColumns(220,1),2);
 });
}
