// Part of the main finance screen, split from main.dart. Same library, so private
// members stay accessible; extensions keep behaviour identical to the old methods.
// ignore_for_file: invalid_use_of_protected_member
part of '../main.dart';

extension _Forms on _FinanceState {
 Future<void> deleteTransactionWithUndo(int id)async{
  final confirmed=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
   title:LText('Delete this transaction?'),
   content:LText('You can restore it using Undo while the confirmation bar is visible.'),
   actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:LText('Cancel')),
    FilledButton(onPressed:()=>Navigator.pop(c,true),child:LText('Delete'))]));
  if(confirmed!=true||!mounted||writing)return;
  writing=true;
  try{
   final removed=await store.deleteTransactionForUndo(id);
   refresh();
   if(!mounted)return;
   if(removed==null){inputError('This transaction was already removed.');return;}
   showTransactionUndo(removed);
  }catch(e){if(mounted)inputError('Could not delete the transaction: $e');}
  finally{writing=false;}
 }
 void showTransactionUndo(RowData removed,{bool retry=false}){
  var restoring=false;
  final messenger=ScaffoldMessenger.of(context);
  messenger.clearSnackBars();
  messenger.removeCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
   persist:false,duration:Duration(seconds:5),
   content:LText(retry?'Could not restore. Tap Undo to retry.':'Transaction deleted.'),
   action:SnackBarAction(label:tr(context,'Undo'),onPressed:()async{
    if(restoring)return;
    restoring=true;
    try{
     await store.restoreDeletedTransaction(removed);
     refresh();
     if(mounted)inputError('Transaction restored.');
    }catch(e){if(mounted)showTransactionUndo(removed,retry:true);}
   })));
 }

 Future<void> confirmDelete(String title,Future<void> Function() action,{String message='This permanently removes the selected local record.',String? saved}) async {
  final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:LText(title),content:LText(message),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:LText('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:LText('Delete'))]));
  if(ok==true)await (saved==null?execute(action):execute(action,saved:saved));
 }
 /// Scrollable form with a fixed action area that clears Android's system bar.
 Future<void> sheet(String title,Widget Function(BuildContext,StateSetter) builder,
  {Widget Function(BuildContext,StateSetter)? footer,bool fullScreen=false,String Function()? liveTitle}) async{
  await showModalBottomSheet(
   context:context,isScrollControlled:true,useSafeArea:true,
   showDragHandle:true,backgroundColor:Theme.of(context).scaffoldBackgroundColor,
   constraints:BoxConstraints(maxHeight:MediaQuery.sizeOf(context).height*(fullScreen ? .98 : .92)),
   builder:(c)=>AnimatedPadding(
    duration:MediaQuery.disableAnimationsOf(c)?Duration.zero:Duration(milliseconds:180),curve:Curves.easeOut,
    padding:EdgeInsets.only(bottom:MediaQuery.viewInsetsOf(c).bottom),
    child:SafeArea(top:false,bottom:true,child:Padding(
     padding:EdgeInsets.symmetric(horizontal:18),
     child:StatefulBuilder(builder:(c,rebuild)=>Column(
      mainAxisSize:MainAxisSize.min,children:[
       Padding(padding:EdgeInsets.only(bottom:12),
        child:Align(alignment:AlignmentDirectional.centerStart,
         child:Row(children:[Expanded(child:LText(liveTitle?.call()??title,style:TextStyle(fontFamily:'Bricolage',fontSize:23,color:ink,fontWeight:FontWeight.w800))),
         if(fullScreen)IconButton(key:ValueKey('close-transaction'),tooltip:tr(context,'Close transaction'),onPressed:()=>Navigator.pop(c),
          style:IconButton.styleFrom(backgroundColor:surface,side:BorderSide(color:line),fixedSize:Size(44,44)),icon:PaydayAppIcon(Icons.close,size:20))]))),
       Flexible(child:SingleChildScrollView(
        keyboardDismissBehavior:ScrollViewKeyboardDismissBehavior.onDrag,
        padding:EdgeInsets.only(bottom:footer==null?24:12),
        child:builder(c,rebuild))),
       if(footer!=null)...[Divider(height:1,thickness:1,color:line),Padding(padding:EdgeInsetsDirectional.fromSTEB(0,10,0,14),
        child:SizedBox(width:double.infinity,child:footer(c,rebuild)))],
      ],
     )),
    )),
   ),
  );
 }
 Widget field(TextEditingController c,String label,{bool number=false,int lines=1,ValueChanged<String>? onChanged})=>Padding(padding:EdgeInsets.only(bottom:12),
  child:TextField(controller:c,maxLines:lines,onChanged:onChanged,keyboardType:number?TextInputType.numberWithOptions(decimal:true):TextInputType.text,
   decoration:InputDecoration(labelText:tr(context,label),isDense:true)));
 int? amount(TextEditingController c,{bool allowZero=false}){
  return allowZero?parseMoneyCents(c.text,allowZero:true):evalAmountCents(c.text);
 }
 void inputError(String message){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:LText(message)));}
 Future<void> transactionForm(RowData? existing,{RowData? payBill,String? initialType,RowData? copyFrom,int? initialAmountCents,DateTime? initialDate,String? initialWallet}) async{
  // Kridi money moves are managed from Kridi, so its balance and history stay in step.
  final kridiRow=existing??copyFrom;
  if(kridiRow!=null&&(st(kridiRow,'type')==kridiIn||st(kridiRow,'type')==kridiOut)){openTool(7);return;}
  final d=await store.snapshot();if(!mounted)return;
  final prefill=payBill==null?null:prepareBillPayment(
    name:st(payBill,'name'),
    category:st(payBill,'category'),
    code:st(payBill,'code'),
    billAmountCents:val(payBill,'amount'),
    alreadyPaidCents:billPaid(d,payBill),
  );
  if(prefill!=null && prefill.amountCents<=0){
    inputError('This bill is fully paid. No remaining payment is due.');
    return;
  }
  List<String> categoriesFor(String entry,{bool editing=false})=>categoryChoices(d,entry,
   existing:editing&&existing!=null?st(existing,'category'):null);
  final desc=TextEditingController(text:existing==null?(prefill?.description??''):st(existing,'description'));
  final note=TextEditingController(text:existing==null?'':st(existing,'note'));
  final bill=TextEditingController(text:existing==null?(prefill?.billId??''):st(existing,'bill_id'));
  final amt=TextEditingController(text:existing==null?(prefill==null?'':inputNumber(prefill.amountCents)):inputNumber(val(existing,'amount')));
  // Opened from the "not enough money" dialog: the missing amount, on the expense's own date.
  if(existing==null&&prefill==null&&initialAmountCents!=null&&initialAmountCents>0)amt.text=inputNumber(initialAmountCents);
  var type=existing==null?(prefill?.type??initialType??'Expense'):st(existing,'type');
  // A new expense starts with no category: a silent default would file a taxi
  // or a phone top-up under Groceries and quietly corrupt the budgets.
  var category=existing==null?(prefill?.category??(type=='Income'?'Salary':type.startsWith('Savings')?'Savings':'')):st(existing,'category');
  // Duplicate: same details as a new entry dated today (bill link not copied).
  if(existing==null&&copyFrom!=null){
   desc.text=st(copyFrom,'description');note.text=st(copyFrom,'note');amt.text=inputNumber(val(copyFrom,'amount'));
   type=st(copyFrom,'type');category=st(copyFrom,'category');
  }
  var cats=categoriesFor(type,editing:existing!=null);
  if(category.isNotEmpty&&!cats.contains(category)){if(prefill!=null){cats=[category,...cats];}else{category=cats.first;}}
  var date=existing==null?(initialDate??(prefill!=null||copyFrom!=null||month==monthKey(DateTime.now())?DateTime.now():selected)):parseDay(st(existing,'date'));
  var submitting=false;
  String? amountError;
  var categoryMissing=false;
  List<(String,int)>? splits;var keepAsQuickAdd=false;
  final lastCategory=Ledger(d).setting(lastExpenseCategoryKey)??'';
  var allCategories=false;
  // Keep the grid stable after opening the form.
  String? categoryAnchor=category.isNotEmpty?category:type=='Expense'?lastCategory:null;
  final amountFieldKey=GlobalKey();
  final categorySectionKey=GlobalKey();
  void revealField(GlobalKey key){
   WidgetsBinding.instance.addPostFrameCallback((_){
    final target=key.currentContext;
    if(target==null||!target.mounted)return;
    Scrollable.ensureVisible(target,alignment:.1,
     duration:MediaQuery.disableAnimationsOf(target)?Duration.zero:Duration(milliseconds:220),curve:Curves.easeOut);
   });
  }
  // Wallet choice appears only once Cash & Bank tracking is on.
  final walletSetup=WalletSetup.decode(Ledger(d).setting(walletSetupKey));
  var wallet=existing!=null?(st(existing,'account')=='Bank'?'Bank':'Cash'):initialWallet!=null?(initialWallet=='Bank'?'Bank':'Cash'):(Ledger(d).setting(walletLastKey)=='Bank'?'Bank':'Cash');
  // Faster entry: a brand-new entry starts on the amount, and the rarely used
  // fields stay folded away unless they already hold something.
  final fresh=existing==null&&prefill==null&&copyFrom==null;
  var details=desc.text.isNotEmpty||note.text.isNotEmpty||bill.text.isNotEmpty;
  bool sameDay(DateTime a,DateTime b)=>a.year==b.year&&a.month==b.month&&a.day==b.day;
  DateTime dayOffset(int days){final n=DateTime.now();return DateTime(n.year,n.month,n.day+days);}
  String liveTitle()=>existing!=null?'Edit transaction':prefill!=null?'Record bill payment':copyFrom!=null?'Duplicate transaction':
   type=='Expense'?'Add expense':type=='Income'?'Add income':'Savings transfer';
  await sheet(existing==null?(prefill==null?(copyFrom==null?'New transaction':'Duplicate transaction'):'Record bill payment'):'Edit transaction',liveTitle:liveTitle,(c,rebuild)=>AbsorbPointer(absorbing:submitting,child:Column(children:[
   if(prefill!=null)Padding(padding:EdgeInsets.only(bottom:12),child:LText(
      'Prefilled from your bill. You can change every field; the payment date defaults to today, not the bill due date.',
      style:TextStyle(color:jade,fontSize:PaydayType.caption,fontWeight:FontWeight.w600))),
   Container(padding:EdgeInsets.all(4),decoration:BoxDecoration(
    color:isDark?PaydayColors.darkSurfaceHigh:PaydayColors.surfaceHigh,borderRadius:BorderRadius.circular(PaydayRadius.pill)),
    child:Row(children:['Expense','Income','Savings'].map((entry){
     final selected=entry=='Savings'?type.startsWith('Savings'):type==entry;
     return Expanded(child:Semantics(selected:selected,child:TextButton(style:TextButton.styleFrom(
      padding:EdgeInsets.symmetric(vertical:12,horizontal:2),backgroundColor:selected?surface:Colors.transparent,
      foregroundColor:selected?ink:muted,elevation:selected?1:0,shadowColor:Colors.black26,shape:StadiumBorder()),
      onPressed:submitting?null:(){
       if(selected)return;
       rebuild((){
        splits=null;keepAsQuickAdd=false;categoryMissing=false;amountError=null;
        type=entry=='Savings'?'Savings out':entry;cats=categoriesFor(type);category=entry=='Expense'?'':cats.contains(entry=='Income'?'Salary':'Savings')?
         (entry=='Income'?'Salary':'Savings'):cats.first;allCategories=false;
        categoryAnchor=category.isNotEmpty?category:entry=='Expense'?lastCategory:null;
       });
      },child:LText(entry,style:TextStyle(fontSize:14,fontWeight:FontWeight.w700)))));
    }).toList())),
   if(type.startsWith('Savings'))...[
    SizedBox(height:14),
    Row(children:[
     Expanded(child:OutlinedButton(style:OutlinedButton.styleFrom(backgroundColor:type=='Savings out'?jade.withValues(alpha:.12):Colors.transparent,
      side:BorderSide(color:type=='Savings out'?jade:line),padding:EdgeInsets.symmetric(horizontal:5,vertical:12)),
      onPressed:submitting?null:()=>rebuild(()=>type='Savings out'),child:LText('Add to savings',style:TextStyle(fontSize:PaydayType.caption)))),
     SizedBox(width:8),
     Expanded(child:OutlinedButton(style:OutlinedButton.styleFrom(backgroundColor:type=='Savings in'?jade.withValues(alpha:.12):Colors.transparent,
      side:BorderSide(color:type=='Savings in'?jade:line),padding:EdgeInsets.symmetric(horizontal:5,vertical:12)),
      onPressed:submitting?null:()=>rebuild(()=>type='Savings in'),child:LText('Take from savings',style:TextStyle(fontSize:PaydayType.caption)))),
    ]),SizedBox(height:6),LText(type=='Savings out'?'Moves available money into savings.':'Returns saved money to your available balance.',
     style:TextStyle(fontSize:PaydayType.caption,color:muted),textAlign:TextAlign.center),
   ],
   SizedBox(height:18),
   TextField(key:amountFieldKey,controller:amt,autofocus:fresh,textInputAction:TextInputAction.done,textDirection:TextDirection.ltr,onChanged:(_)=>rebuild(()=>amountError=null),textAlign:TextAlign.center,keyboardType:TextInputType.numberWithOptions(decimal:true),
    style:TextStyle(fontFamily:'Bricolage',fontSize:34,fontWeight:FontWeight.w800,color:ink),
    decoration:InputDecoration(labelText:tr(context,'Amount (${currencyLabel(currency,language)})'),floatingLabelBehavior:FloatingLabelBehavior.always,
     errorText:amountError==null?null:tr(context,amountError!),labelStyle:TextStyle(fontWeight:FontWeight.w700,color:muted),hintText:inputNumber(0),hintStyle:TextStyle(color:muted.withValues(alpha:.45)),
     filled:true,fillColor:surface,contentPadding:EdgeInsets.symmetric(horizontal:16,vertical:18),
     border:OutlineInputBorder(borderRadius:BorderRadius.circular(PaydayRadius.lg),borderSide:BorderSide(color:jade,width:2)),
     enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(PaydayRadius.lg),borderSide:BorderSide(color:line)),
     focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(PaydayRadius.lg),borderSide:BorderSide(color:jade,width:2)))),
   SizedBox(height:8),
   // Sums like 85+40: the keyboard has no + key, so these add the sign.
   Wrap(spacing:6,runSpacing:6,crossAxisAlignment:WrapCrossAlignment.center,children:[
    for(final op in const ['+','−','×','÷'])SizedBox(width:PaydayControl.target,height:PaydayControl.target,child:OutlinedButton(
     key:ValueKey('amount-op-$op'),style:OutlinedButton.styleFrom(padding:EdgeInsets.zero,backgroundColor:isDark?PaydayColors.darkIconDisc:PaydayColors.mintTint,side:BorderSide.none,
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12))),
     onPressed:(){final t=amt.text.trimRight();if(t.isEmpty)return;rebuild((){amt.text=t+op;amt.selection=TextSelection.collapsed(offset:amt.text.length);amountError=null;});},
     child:Text(op,style:TextStyle(fontFamily:'Bricolage',fontSize:20,fontWeight:FontWeight.w800,color:jade)))),
    if(isAmountExpression(amt.text))Text('= ${evalAmountCents(amt.text)==null?'…':money(evalAmountCents(amt.text)!)}',key:ValueKey('amount-result'),
     style:TextStyle(fontWeight:FontWeight.w800,color:jade)),
    if(existing==null)TextButton.icon(key:ValueKey('transaction-paste'),onPressed:()async{
     final m=await pasteBankMessage();if(m==null||!c.mounted)return;
     rebuild((){amt.text=inputNumber(m.amountCents);amountError=null;if(m.merchant.isNotEmpty){desc.text=m.merchant;details=true;}
      if(m.date!=null)date=m.date!;if(m.income&&type!='Income'){splits=null;type='Income';cats=categoriesFor(type);category=cats.contains('Salary')?'Salary':cats.first;categoryAnchor=category;allCategories=false;categoryMissing=false;keepAsQuickAdd=false;}});
    },icon:PaydayAppIcon(Icons.content_paste,size:18),label:LText('Paste SMS')),
   ]),
   SizedBox(height:10),
   Align(key:categorySectionKey,alignment:AlignmentDirectional.centerStart,child:LText('Category',style:TextStyle(fontWeight:FontWeight.w700,fontSize:14,color:muted))),
   if(categoryMissing&&category.isEmpty)Align(alignment:AlignmentDirectional.centerStart,child:Padding(padding:EdgeInsets.only(top:4),
    child:LText('Choose a category.',key:ValueKey('transaction-category-missing'),style:TextStyle(fontWeight:FontWeight.w700,fontSize:PaydayType.caption,color:danger)))),
   SizedBox(height:12),
   if(splits==null)LayoutBuilder(builder:(context,limits){
    final ordered=orderedTransactionCategories(cats,anchor:categoryAnchor);
    final scale=MediaQuery.textScalerOf(c).scale(PaydayType.caption)/PaydayType.caption;
    final columns=transactionCategoryColumns(limits.maxWidth,scale),slots=columns*2;
    final hasMore=ordered.length>slots;
    final collapsed=hasMore?ordered.take(slots-1).toList():ordered;
    final showAll=allCategories||category.isNotEmpty&&!collapsed.contains(category);
    final choices=showAll?ordered:collapsed;
    final tileWidth=(limits.maxWidth-8*(columns-1))/columns;
    final tileHeight=max(86.0,46+MediaQuery.textScalerOf(c).scale(PaydayType.caption)*3.6);
    return Wrap(key:ValueKey('transaction-category-grid'),spacing:8,runSpacing:8,children:[
     ...choices.map((name)=>SizedBox(width:tileWidth,height:tileHeight,child:Semantics(selected:name==category,child:Tooltip(
      message:categoryLabel(context,name),excludeFromSemantics:true,child:OutlinedButton(
      key:ValueKey('transaction-category-$name'),
      style:OutlinedButton.styleFrom(padding:EdgeInsets.all(4),backgroundColor:name==category?(isDark?PaydayColors.darkIconDisc:PaydayColors.mintTint):surface,foregroundColor:ink,
       side:BorderSide(color:name==category?jade:line,width:name==category?2:1),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(PaydayRadius.lg))),
      onPressed:(){FocusScope.of(c).unfocus();rebuild((){category=name;categoryMissing=false;});},child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
       PaydayCategoryIcon(name,size:24,bare:true),SizedBox(height:4),
       Flexible(child:categoryLabel(context,name).trim().contains(RegExp(r'\s'))
        ?LText(name,category:true,textAlign:TextAlign.center,maxLines:3,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:PaydayType.caption,fontWeight:FontWeight.w700,color:ink))
        :FittedBox(fit:BoxFit.scaleDown,child:LText(name,category:true,textAlign:TextAlign.center,maxLines:1,softWrap:false,style:TextStyle(fontSize:PaydayType.caption,fontWeight:FontWeight.w700,color:ink)))),
      ])))))),
     if(!showAll&&hasMore)SizedBox(width:tileWidth,height:tileHeight,child:OutlinedButton(
      key:ValueKey('transaction-category-more'),style:OutlinedButton.styleFrom(padding:EdgeInsets.all(4),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(PaydayRadius.lg))),
      onPressed:()=>rebuild(()=>allCategories=true),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
       PaydayAppIcon(Icons.grid_view,size:24),SizedBox(height:4),
       Flexible(child:LText('More',style:TextStyle(fontSize:PaydayType.caption,fontWeight:FontWeight.w700,color:ink)))]))),
    ]);
   }),
   if(type=='Expense'&&existing==null&&prefill==null)...[
    SizedBox(height:8),
    contentCard(Column(children:[
     listRow(key:ValueKey('transaction-split'),leading:iconTile(Icons.call_split,size:36),title:rowTitle('Split this expense'),
      subtitle:splits==null?'One receipt, several categories':splits!.map((p)=>'${categoryLabel(context,p.$1)} ${money(p.$2)}').join(' · '),
      trailing:PaydayAppIcon(Icons.chevron_right,size:18,color:muted),onTap:()async{
       final total=amount(amt);if(total==null){rebuild(()=>amountError='Enter a positive amount.');revealField(amountFieldKey);return;}
       FocusScope.of(c).unfocus();
       final parts=await splitForm(categoriesFor('Expense'),total,category,initialParts:splits);
       if(parts!=null&&c.mounted)rebuild((){splits=parts;category=parts.first.$1;keepAsQuickAdd=false;categoryMissing=false;amountError=null;});
      }),
     if(splits!=null)...[
      if(amountError==null&&splits!.fold<int>(0,(n,p)=>n+p.$2)!=amount(amt))Padding(padding:EdgeInsets.all(8),child:PaydayTag('The amount changed. Split the expense again.',color:danger)),
      Divider(height:1,color:line),TextButton(onPressed:()=>rebuild((){
      splits=null;categoryAnchor=category;amountError=null;
     }),child:LText('Remove split'))],
    ])),
   ],
   SizedBox(height:8),
   if(type=='Expense'&&category.isNotEmpty)Builder(builder:(_){
    final key=monthKey(date),typed=amount(amt)??0;
    final amounts=splits==null?{category:typed}:
     splits!.fold<int>(0,(n,p)=>n+p.$2)==typed?splitCategoryTotals(splits!):<String,int>{};
    return Column(children:[
     for(final entry in amounts.entries)Builder(builder:(_){
      final limit=budgetFor(d,key,entry.key),name=categoryLabel(context,entry.key);
      final spent=monthTransactionsFor(d,key).where((t)=>st(t,'type')=='Expense'&&st(t,'category')==entry.key&&val(t,'id')!=(existing==null?-1:val(existing,'id'))).fold(0,(n,t)=>n+val(t,'amount'));
      final left=limit-spent-entry.value;
      final label=limit<=0?'No budget set for $name':entry.value<=0?'${money(limit-spent)} left in $name':
       left<0?'$name would be ${money(-left)} over':'${money(left)} left in $name after this';
      return Padding(padding:EdgeInsets.only(top:4,bottom:8),child:PaydayTag(label,color:left<0&&limit>0?danger:null));
     }),
     if(amounts.isNotEmpty)SizedBox(height:6),
    ]);
   }),
   if(type=='Income')Align(alignment:AlignmentDirectional.centerStart,child:TextButton.icon(
    icon:PaydayAppIcon(Icons.tune_outlined),label:LText('Manage income categories'),
    onPressed:submitting?null:()async{
     await incomeCategoriesForm();
     final fresh=await store.snapshot();
     if(c.mounted) {
       rebuild((){d.clear();d.addAll(fresh);cats=categoriesFor(type,editing:existing!=null);
      if(!cats.contains(category)){category=cats.first;categoryAnchor=category;}});
     }
    })),
   if(walletSetup!=null)Padding(padding:EdgeInsets.only(top:16),child:Row(children:[
    Expanded(child:LText(type=='Income'||type=='Savings in'?'Received in':'Paid from',style:TextStyle(fontWeight:FontWeight.w700,fontSize:14,color:muted))),
    for(final w in walletNames)Padding(padding:EdgeInsetsDirectional.only(start:8),child:PaydayPill(key:ValueKey('wallet-$w'),label:w,
     icon:w=='Cash'?Icons.payments_outlined:Icons.account_balance_wallet_outlined,selected:wallet==w,onTap:()=>rebuild(()=>wallet=w))),
   ])),
   SizedBox(height:16),
   // One tap for the usual dates; the calendar is there for anything else.
   Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:Wrap(spacing:8,runSpacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
    PaydayPill(key:ValueKey('transaction-date-today'),label:'Today',selected:sameDay(date,dayOffset(0)),onTap:()=>rebuild(()=>date=dayOffset(0))),
    PaydayPill(key:ValueKey('transaction-date-yesterday'),label:'Yesterday',selected:sameDay(date,dayOffset(-1)),onTap:()=>rebuild(()=>date=dayOffset(-1))),
    OutlinedButton.icon(key:ValueKey('transaction-date-pick'),style:OutlinedButton.styleFrom(backgroundColor:surface,foregroundColor:ink,side:BorderSide(color:line),shape:StadiumBorder(),minimumSize:Size(0,40),padding:EdgeInsets.symmetric(horizontal:12)),
     icon:PaydayAppIcon(Icons.calendar_today_outlined,size:16),onPressed:()async{final today=dayOffset(0);final p=await showDatePicker(context:c,initialDate:date,firstDate:DateTime(2000),lastDate:date.isAfter(today)?date:today);if(p!=null)rebuild(()=>date=p);},
     label:Text(localizedShortDay(date,language),style:TextStyle(fontWeight:FontWeight.w700))),
    ])),
    TextButton(key:ValueKey('transaction-more-details'),style:TextButton.styleFrom(padding:EdgeInsets.symmetric(horizontal:6),minimumSize:Size(44,40)),onPressed:()=>rebuild(()=>details=!details),
     child:LText(details?'Hide note':'+ Note',style:TextStyle(fontWeight:FontWeight.w700))),
   ]),
   if(details)...[SizedBox(height:12),field(desc,'Description'),field(note,'Note (optional)'),field(bill,'Bill ID (optional)')],
   if(type=='Expense'&&existing==null&&prefill==null&&splits==null)...[
    SizedBox(height:8),
    contentCard(listRow(key:ValueKey('transaction-quick-add'),leading:iconTile(Icons.bolt_outlined,size:36),title:rowTitle('Save as quick add'),
     subtitle:'Shows on Home for one-tap entry',trailing:Switch(value:keepAsQuickAdd,onChanged:(v)=>rebuild(()=>keepAsQuickAdd=v)),
     onTap:()=>rebuild(()=>keepAsQuickAdd=!keepAsQuickAdd))),
   ],
   if(existing!=null)TextButton.icon(key:ValueKey('duplicate-transaction'),onPressed:()async{Navigator.pop(c);await transactionForm(null,copyFrom:existing);},
    icon:PaydayAppIcon(Icons.copy_outlined),label:LText('Duplicate as new (today)')),
   if(existing!=null)TextButton(onPressed:()async{Navigator.pop(c);await deleteTransactionWithUndo(val(existing,'id'));},child:LText('Delete transaction',style:TextStyle(color:danger)))
  ])),footer:(c,rebuild)=>FilledButton(
   key:ValueKey('save-transaction'),style:FilledButton.styleFrom(minimumSize:Size.fromHeight(52)),
   onPressed:submitting?null:()async{
    if(submitting)return;
    final cents=amount(amt);
    if(cents==null){rebuild(()=>amountError='Enter a positive amount.');revealField(amountFieldKey);return;}
    // Shown inside the sheet: a snackbar would sit behind the full-height sheet.
    if(category.isEmpty){rebuild(()=>categoryMissing=true);revealField(categorySectionKey);return;}
    if(splits!=null&&splits!.fold<int>(0,(n,p)=>n+p.$2)!=cents){rebuild(()=>amountError='The amount changed. Split the expense again.');revealField(amountFieldKey);return;}
    if(splits!=null&&bill.text.trim().isNotEmpty){rebuild(()=>amountError='Remove the bill ID before splitting this expense.');revealField(amountFieldKey);return;}
    // Lock the form through both asynchronous balance checks and the write.
    FocusScope.of(c).unfocus();
    rebuild(()=>submitting=true);
    var completed=false;
    try{
    if(type=='Expense'&&!await ensureMonthHas(cents,date,existing:existing,wallet:walletSetup==null?null:wallet))return;
    if(!c.mounted)return;
    if(walletSetup!=null&&(type=='Expense'||type=='Savings out')){
     final old=existing!=null&&(st(existing,'type')=='Expense'||st(existing,'type')=='Savings out')&&(st(existing,'account').isEmpty?'Cash':st(existing,'account'))==wallet?val(existing,'amount'):0;
     if(!await ensureWalletHas(wallet,cents,replacing:old))return;
    }
    if(!c.mounted)return;
    final success=splits!=null?await execute(()=>store.saveSplitExpense(date:dayKey(date),parts:splits!,total:cents,
     description:desc.text.trim(),note:note.text.trim().isEmpty?tr(context,'Split'):note.text.trim(),account:walletSetup==null?null:wallet),
     saved:'Saved. {0} split across {1} categories.'.replaceAll('{0}',money(cents)).replaceAll('{1}','${splits!.length}')):await execute(()=>store.saveTransaction(
      id:existing==null?null:val(existing,'id'),date:dayKey(date),
      type:type,category:category,amount:cents,
      description:desc.text.trim(),note:note.text.trim(),billId:bill.text.trim(),account:walletSetup==null?null:wallet),
      saved:existing!=null?'Changes saved.':type=='Savings out'?'Saved. ${money(cents)} moved to savings.':
       type=='Savings in'?'Saved. ${money(cents)} taken from savings.':'Saved. ${money(cents)} added to ${categoryLabel(context,category)}.');
    completed=success;
    if(c.mounted&&success)Navigator.pop(c);
    if(success&&walletSetup!=null)unawaited(store.setSetting(walletLastKey,wallet).catchError((_){}));
    if(success&&type=='Expense'){
     unawaited(store.setSetting(lastExpenseCategoryKey,category).catchError((_){}));
     if(keepAsQuickAdd&&splits==null){
      final now=await store.snapshot();
      final qs=decodeQuickAdds(Ledger(now).setting(quickAddKey));
      final label=desc.text.trim().isEmpty?categoryLabel(context,category):desc.text.trim();
      qs.add(QuickAdd(label,cents,category,walletSetup==null?null:wallet));
      await store.setSetting(quickAddKey,encodeQuickAdds(qs));refresh();
     }
    }
    if(success&&type=='Expense') {
      if(splits!=null){
       for(final entry in splitCategoryTotals(splits!).entries){await warnIfBudgetCrossed(entry.key,monthKey(date),entry.value,0);}
      }else{
       await warnIfBudgetCrossed(category,monthKey(date),cents,
        existing!=null&&st(existing,'type')=='Expense'&&st(existing,'category')==category&&st(existing,'date').startsWith(monthKey(date))?val(existing,'amount'):0);
      }
    }
    }finally{if(c.mounted&&!completed)rebuild(()=>submitting=false);}
   },
   child:LText(submitting?'Saving…':existing!=null?'Save changes':
    type=='Expense'?'Save expense':type=='Income'?'Save income':type=='Savings out'?'Move to savings':'Take from savings'),
  ),fullScreen:true);
 }
 /// After saving an expense, says once when its category reaches 85% or goes over.
 Future<void> warnIfBudgetCrossed(String category,String key,int cents,int replacedAmount)async{
  try{
   final d=await store.snapshot();
   final budget=budgetFor(d,key,category);
   final after=categoryMonthTotal(list(d,'transactions'),category,key);
   final crossing=budgetCrossing(before:after-cents+replacedAmount,after:after,budget:budget);
   if(crossing==null||!mounted)return;
   final name=categoryLabel(context,category);
   inputError(crossing==BudgetCrossing.overBudget?'$name is ${money(after-budget)} over this month.':
    '$name has used ${(after*100/budget).round()}% of its budget.');
  }catch(_){}
 }
 Future<void> copyBudgetForm(Map<String,List<RowData>> d)async{
  final targetMonth=month;
  final rows=list(d,'budgets');
  final plan=BudgetCopyPlan(rows,targetMonth);
  final expected=budgetCopyState(rows,targetMonth);
  var saving=false;
  String? error;
  await sheet('Copy last month’s budget',(c,rebuild)=>Column(
   crossAxisAlignment:CrossAxisAlignment.start,children:[
    LText('${monthLabel(monthFromKey(plan.sourceMonth))} → ${monthLabel(monthFromKey(targetMonth))}',
     style:TextStyle(fontWeight:FontWeight.bold)),
    SizedBox(height:12),
    LText('Existing entries stay unchanged, including amounts set to zero. Only missing entries below will be added. This copies your plan, not transactions or bill payments.'),
    SizedBox(height:12),
    if(plan.additions.isEmpty)LText('Nothing to copy. The previous month has no missing entries to add.'),
    ...plan.additions.map((r)=>Padding(padding:EdgeInsets.symmetric(vertical:8),
     child:Row(children:[Expanded(child:LText(st(r,'category'),category:true)),SizedBox(width:8),LText(money(val(r,'amount')))]))),
    Divider(),LText('Planned income after copy: ${money(plan.income)}'),
    LText('Assigned after copy: ${money(plan.assigned)}'),
    SizedBox(height:8),
    if(!plan.allowed)LText('Cannot copy: allocations exceed planned income by ${money(plan.exceededBy)}. Update this month’s income plan or reduce existing allocations, then try again.',
     style:TextStyle(color:danger)),
    if(error!=null)Padding(padding:EdgeInsets.only(top:12),child:LText(error!,style:TextStyle(color:danger))),
   ]),footer:(c,rebuild)=>FilledButton(
    onPressed:saving||!plan.allowed||plan.additions.isEmpty?null:()async{
     rebuild(()=>saving=true);
     try{
      await store.copyBudget(targetMonth,expectedState:expected);
      refresh();
      if(c.mounted)Navigator.pop(c);
      if(mounted)inputError('Budget copied to $targetMonth. Existing entries were kept.');
     }catch(e){if(c.mounted)rebuild(()=>error=currencyMessage(e.toString()).replaceFirst('Bad state: ',''));}
     finally{if(c.mounted)rebuild(()=>saving=false);}
    },child:LText(saving?'Copying…':'Copy budget')));
 }

 Future<void> budgetForm(Map<String,List<RowData>> d,String category)async{
  final budgetMonth=month;
  final original=Ledger(d).plannedBudget(budgetMonth,category);
  final a=TextEditingController(text:inputNumber(original));
  final initial=checkBudgetAssignment(rows:list(d,'budgets'),month:budgetMonth,
   category:category,proposed:original);
  var saving=false;
  Future<void> notice(BuildContext c,String title,String message)async{
   await showDialog<void>(context:c,builder:(dialog)=>AlertDialog(title:LText(title),content:LText(message),
    actions:[TextButton(onPressed:()=>Navigator.pop(dialog),child:LText('OK'))]));
  }
  await sheet('${categoryLabel(context,category)} · $budgetMonth',(c,rebuild)=>Column(
   crossAxisAlignment:CrossAxisAlignment.start,children:[
    if(category!='Income plan')Padding(padding:EdgeInsets.only(bottom:12),
     child:LText('Maximum total for this category: ${money(initial.maximum)}',
      style:TextStyle(color:muted,fontWeight:FontWeight.w600))),
    field(a,'Budget amount (${currencyLabel(currency,language)})',number:true),
    if(category=='Income plan')TextButton.icon(onPressed:()=>incomeCategoriesForm(),
     icon:PaydayAppIcon(Icons.tune_outlined),label:LText('Manage income categories')),
    if(!['Income plan','Savings goal'].contains(category))TextButton.icon(
     icon:PaydayAppIcon(Icons.delete_outline),label:LText('Delete category'),
     onPressed:saving?null:()async{
      if(await deleteCategoryPrompt(category,budgetMonth)&&c.mounted)Navigator.pop(c);
     }),
   ]),footer:(c,rebuild)=>FilledButton(
    onPressed:saving?null:()async{
     final n=amount(a,allowZero:true);
     if(n==null){await notice(c,'Check the amount','Enter a valid amount with at most two decimal places.');return;}
     rebuild(()=>saving=true);
     try{
      final result=await store.setBudget(budgetMonth,category,n);
      refresh();
      if(!c.mounted)return;
      if(result.fullyAssigned){
       await notice(c,'No more money to assign',
        'Your planned income for $budgetMonth is fully assigned. '
        'Reduce another category or increase planned income to assign more.');
      }
      if(c.mounted)Navigator.pop(c);
     }on BudgetAssignmentException catch(e){
      if(c.mounted)await notice(c,'Budget limit reached',currencyMessage(e.check.message));
     }catch(e){
      if(c.mounted)await notice(c,'Could not save budget','$e');
     }finally{
      if(c.mounted)rebuild(()=>saving=false);
     }
    },child:LText(saving?'Saving…':'Save budget')));
 }
 Future<bool> deleteCategoryPrompt(String name,String categoryMonth)async{
  final confirmed=await showDialog<bool>(context:context,builder:(dialog)=>AlertDialog(
   title:LText('Delete $name?'),
   content:LText('Remove this category from new entries and clear its budget for $categoryMonth. Existing records and other months’ budgets stay unchanged.'),
   actions:[TextButton(onPressed:()=>Navigator.pop(dialog,false),child:LText('Cancel')),
    FilledButton(onPressed:()=>Navigator.pop(dialog,true),child:LText('Delete category'))]));
  if(confirmed!=true)return false;
  return execute(()=>store.deleteCategory(name,month:categoryMonth));
 }
 Future<void> incomeCategoriesForm()async{
  var data=await store.snapshot();if(!mounted)return;
  await sheet('Income categories',(c,rebuild)=>Column(children:[
   LText('Add income sources or remove categories you no longer use. Existing records keep their category.'),
   ...categoryChoices(data,'Income').where((name)=>name!='Uncategorized').map((name)=>ListTile(
    leading:PaydayCategoryIcon(name),title:LText(name,category:true),trailing:IconButton(
     tooltip:tr(context,'Delete $name'),icon:PaydayAppIcon(Icons.delete_outline),onPressed:()async{
      if(await deleteCategoryPrompt(name,month)){
       final fresh=await store.snapshot();if(c.mounted)rebuild(()=>data=fresh);
      }
     }))),
  ]),footer:(c,rebuild)=>FilledButton.icon(icon:PaydayAppIcon(Icons.add),label:LText('Add income category'),
   onPressed:()async{
    await categoryForm(income:true);
    final fresh=await store.snapshot();if(c.mounted)rebuild(()=>data=fresh);
   }));
 }
 Future<void> categoryForm({bool income=false}) async{
  final name=TextEditingController();var group=income?'Income':'Essential';var saving=false;
  await sheet(income?'New income category':'New category',(c,rebuild)=>Column(children:[field(name,'Name'),
   if(!income)DropdownButtonFormField<String>(initialValue:group,items:['Essential','Flexible'].map((x)=>DropdownMenuItem(value:x,child:LText(x))).toList(),onChanged:(v){if(v!=null)group=v;}),
   SizedBox(height:12),FilledButton(onPressed:saving?null:()async{
    rebuild(()=>saving=true);
    final success=await execute(()=>store.addCategory(name.text,group));
    if(c.mounted){if(success){Navigator.pop(c);}else{rebuild(()=>saving=false);}}
   },child:LText(saving?'Saving…':'Add category'))]));
 }
 Future<void> repeatBillForm(RowData bill)async{
  final due=nextBillDue(parseDay(st(bill,'due')));
  var saving=false;
  String? error;
  await sheet('Repeat next month',(c,rebuild)=>Column(
   crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(st(bill,'name'),style:TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
    SizedBox(height:12),LText('Due: ${uiDay(due)}'),
    LText('Amount: ${money(val(bill,'amount'))}'),LText('Category: ${categoryLabel(context,st(bill,'category'))}'),
    SizedBox(height:12),LText('Creates one unpaid bill using the saved details above. Payments stay with the original bill. You can edit the new bill afterward. Repeat it again next month when needed; this does not schedule automatic payments.'),
    if(error!=null)Padding(padding:EdgeInsets.only(top:12),child:LText(error!,style:TextStyle(color:danger))),
   ]),footer:(c,rebuild)=>FilledButton(
    onPressed:saving?null:()async{
     rebuild(()=>saving=true);
     try{
      final created=await store.repeatBill(val(bill,'id'),expected:bill);
      refresh();
      if(c.mounted)Navigator.pop(c);
      if(mounted)inputError(created?'Unpaid bill created for ${uiDay(due)}.':'This bill was already repeated. No duplicate was created.');
     }catch(e){if(c.mounted)rebuild(()=>error=currencyMessage(e.toString()).replaceFirst('Bad state: ',''));}
     finally{if(c.mounted)rebuild(()=>saving=false);}
    },child:LText(saving?'Creating…':'Create next month’s bill')));
 }

 Future<void> billForm(RowData? existing) async {
  final code=TextEditingController(text:existing==null?'B${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}':st(existing,'code'));
  final name=TextEditingController(text:existing==null?'':st(existing,'name'));
  final note=TextEditingController(text:existing==null?'':st(existing,'note'));
  final value=TextEditingController(text:existing==null?'':inputNumber(val(existing,'amount')));
  var date=existing==null?DateTime.now():parseDay(st(existing,'due'));
  var category=existing==null?'Housing':st(existing,'category');
  var repeatMonthly=existing!=null&&val(existing,'repeat_monthly')==1;
  final d=await store.snapshot();if(!mounted)return;
  final billCategories=categoryChoices(d,'Expense',existing:existing==null?null:category);
  if(!billCategories.contains(category))category=billCategories.first;
  await sheet(existing==null?'Add a bill':'Edit bill',(c,rebuild)=>Column(children:[
   field(name,'Bill name'),field(value,'Due amount (${currencyLabel(currency,language)})',number:true),field(note,'Note (optional)'),
   ExpansionTile(tilePadding:EdgeInsets.zero,maintainState:true,title:LText('Bill identifier (advanced)'),children:[field(code,'Unique Bill ID')]),
   DropdownButtonFormField<String>(initialValue:category,items:billCategories.map((name)=>DropdownMenuItem(value:name,child:LText(name,category:true))).toList(),onChanged:(v){if(v!=null)category=v;}),
   TextButton(onPressed:()async{final p=await showDatePicker(context:c,initialDate:date,firstDate:DateTime(2000),lastDate:DateTime(2100));if(p!=null)rebuild(()=>date=p);},child:LText('Due: ${uiDay(date)}')),
   SwitchListTile(key:const Key('bill-repeat-monthly'),contentPadding:EdgeInsets.zero,value:repeatMonthly,onChanged:(v)=>rebuild(()=>repeatMonthly=v),
    title:LText('Repeats monthly'),subtitle:LText('Each new month gets its own unpaid bill on the same day.')),
   FilledButton(onPressed:()async{final n=amount(value);if(n==null)return inputError('Invalid bill amount');final saveSucceeded=await execute(()=>store.saveBill(id:existing==null?null:val(existing,'id'),code:code.text,name:name.text,due:dayKey(date),amount:n,category:category,note:note.text,repeatMonthly:repeatMonthly));if(saveSucceeded&&c.mounted)Navigator.pop(c);if(saveSucceeded&&repeatMonthly)await runRepeatingBills();},child:LText('Save bill')),
   if(existing!=null)Column(children:[
    OutlinedButton.icon(onPressed:()async{Navigator.pop(c);if(mounted)await repeatBillForm(existing);},
     icon:PaydayAppIcon(Icons.repeat),label:LText('Repeat next month')),
    LText('Outstanding: ${money(billOutstanding(val(existing,'amount'),billPaid(d,existing)))}',
      style:TextStyle(color:ink,fontWeight:FontWeight.w700)),
    SizedBox(height:8),
    SizedBox(width:double.infinity,child:FilledButton.tonalIcon(
     onPressed:billOutstanding(val(existing,'amount'),billPaid(d,existing))==0
      ?null:()async{
       Navigator.pop(c);
       if(mounted)await transactionForm(null,payBill:existing);
      },
     icon:PaydayAppIcon(Icons.payments_outlined),
     label:LText(billOutstanding(val(existing,'amount'),billPaid(d,existing))==0
      ?'Bill fully paid':'Record payment'),
    )),
   ]),
   if(existing!=null)TextButton(onPressed:()async{Navigator.pop(c);await confirmDelete('Delete bill?',()=>store.removeBill(val(existing,'id')));},child:LText('Delete bill',style:TextStyle(color:danger)))
  ]));
 }
 Future<void> reserveMovementForm(RowData reserve,String kind) async {
  final adding=kind=='add';
  final d=await store.snapshot();if(!mounted)return;
  final balance=reserveFundedAt(d,reserve,monthKey(DateTime.now()));
  final needed=(val(reserve,'target')-balance).clamp(0,val(reserve,'target')).toInt();
  final amountController=TextEditingController();
  final noteController=TextEditingController();
  var date=DateTime.now();
  await sheet(adding?'Put money aside':'Take money out',(c,rebuild)=>Column(
   crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(st(reserve,'name'),style:TextStyle(fontWeight:FontWeight.w800,fontSize:17,color:ink)),
    SizedBox(height:7),
    LText('Currently set aside: ${money(balance)}',
      style:TextStyle(color:jade,fontWeight:FontWeight.bold)),
    LText(adding?'Still needed: ${money(needed)}':
      'Money returned to spendable cash when you take it out.',
      style:TextStyle(color:muted,fontSize:PaydayType.caption)),
    SizedBox(height:16),
    field(amountController,'Amount (${currencyLabel(currency,language)})',number:true),
    field(noteController,'Note (optional)'),
    Row(children:[PaydayAppIcon(Icons.calendar_today_outlined,size:18),
     TextButton.icon(icon:PaydayAppIcon(Icons.edit_calendar_outlined),
      onPressed:()async{
       final picked=await showDatePicker(context:c,initialDate:date,
        firstDate:DateTime(2000),lastDate:DateTime.now());
       if(picked!=null)rebuild(()=>date=picked);
      },
      label:LText('Transfer date: ${uiDay(date)}'),
     ),
    ]),
    Padding(padding:EdgeInsets.only(top:8),
     child:LText('This is a transfer between spendable cash and your reserve, '
       'not an ordinary expense. Record the actual purchase separately when it occurs.',
       style:TextStyle(color:muted,fontSize:PaydayType.caption))),
   ]),footer:(c,rebuild)=>FilledButton.icon(
    icon:PaydayAppIcon(adding?Icons.savings_outlined:Icons.undo),
    label:LText(adding?'Record money set aside':'Record withdrawal'),
    onPressed:()async{
     final cents=amount(amountController);
     if(cents==null)return inputError('Enter a valid positive amount.');
     if(adding&&cents>needed)return inputError('Amount exceeds the remaining target.');
     if(!adding&&cents>balance)return inputError('Amount exceeds the saved balance.');
     final success=await execute(()=>store.recordReserveMovement(
      reserveId:val(reserve,'id'),date:dayKey(date),kind:kind,
      amount:cents,note:noteController.text));
     if(success&&c.mounted)Navigator.pop(c);
    },
   ));
 }
 Future<void> reserveHistoryForm(RowData reserve) async {
  final d=await store.snapshot();if(!mounted)return;
  final history=reserveHistory(d,val(reserve,'id'));
  await sheet('Reserve transfer history',(c,rebuild)=>Column(
   crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(st(reserve,'name'),style:TextStyle(fontWeight:FontWeight.w800,fontSize:17,color:ink)),
    SizedBox(height:7),
    LText('Opening funds: ${money(val(reserve,'funded'))}',
      style:TextStyle(color:muted)),
    SizedBox(height:10),
    if(history.isEmpty)LText('No deposits or withdrawals recorded yet.'),
    ...history.map((m)=>ListTile(
     contentPadding:EdgeInsets.zero,
     leading:PaydayAppIcon(st(m,'kind')=='add'?Icons.arrow_downward:Icons.arrow_upward,
       color:st(m,'kind')=='add'?jade:amber),
     title:LText(st(m,'kind')=='add'?'Added to reserve':'Taken out of reserve'),
     subtitle:Text('${displayDay(context,st(m,'date'))}${st(m,'note').isEmpty?'':' · ${st(m,'note')}'}'),
     trailing:LText('${st(m,'kind')=='add'?'+':'−'}${money(val(m,'amount'))}',
       style:TextStyle(fontWeight:FontWeight.w800,
         color:st(m,'kind')=='add'?jade:amber)),
    )),
    SizedBox(height:10),
    LText('To correct a previous transfer, record an opposite transfer. '
      'This keeps a dated history of money moving in and out.',
      style:TextStyle(color:muted,fontSize:PaydayType.caption)),
   ]));
 }
 /// Approximate Hijri date for planning, e.g. "≈ 29 Shaʿban 1448".
 String hijriLabel(DateTime date){
  final h=HijriDate.fromGregorian(date);
  return '≈ ${h.day} ${tr(context,hijriMonthNames[h.month-1])} ${h.year}';
 }
 /// Create or edit a goal. A goal with a due date has a monthly amount tied to Safe to
 /// spend; a goal with no due date is flexible and never changes Safe to spend.
 Future<void> reserveForm(RowData? existing)async{
  final name=TextEditingController(text:existing==null?'':st(existing,'name'));
  final target=TextEditingController(text:existing==null?'':inputNumber(val(existing,'target')));
  final funded=TextEditingController(text:existing==null?'0':inputNumber(val(existing,'funded')));
  var hasDate=existing==null||st(existing,'due').isNotEmpty;
  var due=existing==null||st(existing,'due').isEmpty?DateTime(DateTime.now().year,DateTime.now().month+6,1):parseDay(st(existing,'due'));
  var start=existing==null?DateTime.now():monthFromKey(st(existing,'start_month'));
  await sheet(existing==null?'New goal':'Edit goal',(c,rebuild)=>StatefulBuilder(builder:(c,rebuild){
   final t=amount(target),f=amount(funded,allowZero:true)??0;
   final months=hasDate&&t!=null?(((lastSavingMonth(due).year-start.year)*12+lastSavingMonth(due).month-start.month+1).clamp(1,1000)).toInt():0;
   final share=hasDate&&t!=null?monthlyReserveTopUp(t,f,due,DateTime(start.year,start.month)):0;
   return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   if(existing==null)...[
    Wrap(spacing:8,runSpacing:8,children:[for(final p in SeasonPreset.values)PaydayPill(key:ValueKey('season-${p.name}'),label:seasonPresetNames[p]!,
     selected:name.text==tr(context,seasonPresetNames[p]!),onTap:()=>rebuild((){
      name.text=tr(context,seasonPresetNames[p]!);due=seasonDueDate(p,DateTime.now());hasDate=true;
      start=DateTime(DateTime.now().year,DateTime.now().month);
     }))]),
    SizedBox(height:16),
   ],
   field(name,'Goal name'),
   field(target,'Total target (${currencyLabel(currency,language)})',number:true),
   if(existing==null)field(funded,'Already put aside before using Payday (${currencyLabel(currency,language)})',number:true),
   if(existing!=null)Padding(padding:EdgeInsets.only(bottom:10),
     child:LText('Original opening funds: ${money(val(existing,'funded'))}. '
      'Use Add money / Take out to record changes.',
      style:TextStyle(color:muted,fontSize:PaydayType.caption))),
   SwitchListTile(key:ValueKey('goal-has-date'),contentPadding:EdgeInsets.zero,value:hasDate,
    title:LText('Set a due date'),subtitle:LText('Without a date the goal is flexible and does not change Safe to spend.'),
    onChanged:(v)=>rebuild(()=>hasDate=v)),
   if(hasDate)...[
    TextButton(key:ValueKey('goal-due'),onPressed:()async{final p=await showDatePicker(context:c,initialDate:due,
     firstDate:DateTime(2000),lastDate:DateTime(2100));if(p!=null)rebuild(()=>due=p);},
     child:LText('Ready by ${shortDay(dayKey(due))}')),
    Padding(padding:EdgeInsetsDirectional.only(start:12,bottom:6),child:LText(hijriLabel(due),style:TextStyle(color:muted,fontSize:PaydayType.caption))),
    if(t!=null&&t>f)Container(key:ValueKey('goal-plan'),width:double.infinity,padding:EdgeInsets.all(12),margin:EdgeInsets.only(top:4,bottom:8),
     decoration:BoxDecoration(color:jade.withValues(alpha:.07),borderRadius:BorderRadius.circular(PaydayRadius.md)),
     child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      LText('Set aside each month: ${money(share)}',style:TextStyle(fontWeight:FontWeight.w700,color:jade,fontSize:13)),
      if(months>1)LText('for $months months',style:TextStyle(fontSize:PaydayType.caption,color:muted)),
      SizedBox(height:2),LText('Held back from your Safe to spend each month.',style:TextStyle(fontSize:PaydayType.caption,color:muted)),
     ])),
   ],
   if(existing!=null)TextButton(onPressed:()async{
     Navigator.pop(c);
     final d=await store.snapshot();if(!mounted)return;
     final saved=Ledger(d).reserveFundedAt(existing,'9999-12'),goal=st(existing,'name').trim(),aim=val(existing,'target');
     final keep=saved<aim&&saved>0;
     await confirmDelete('Delete goal?',()=>store.deleteReserveKeepingMoney(val(existing,'id')),
      message:keep?'${money(saved)} moves back to Savings.':'The goal is removed with its history.',
      saved:keep?'Moved to Savings: $goal.':'Goal deleted.');
    },child:LText('Delete goal',style:TextStyle(color:danger))),
  ]);
  }),footer:(c,rebuild)=>FilledButton(key:ValueKey('goal-save'),
   onPressed:()async{
    final t=amount(target),f=amount(funded,allowZero:true);
    if(t==null||f==null||f>t||(hasDate&&due.isBefore(DateTime(start.year,start.month)))){
     return inputError('Check the target, opening funds and dates.');
    }
    // A date that is almost here is only a warning, never a reason to block or to take the rest from this month's budget.
    final tooClose=hasDate&&t>f&&due.difference(DateTime.now()).inDays<30&&!due.isBefore(DateTime(DateTime.now().year,DateTime.now().month,DateTime.now().day));
    if(tooClose){
     final keepDate=await showDialog<bool>(context:c,builder:(dialog)=>AlertDialog(
      key:ValueKey('goal-close-dialog'),
      title:LText('The due date is very close'),
      content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
       LText('There is little time left to reach this goal. Pick a later date or add money now.'),
       SizedBox(height:12),
       Container(width:double.infinity,padding:EdgeInsets.all(12),decoration:BoxDecoration(color:amber.withValues(alpha:.12),borderRadius:BorderRadius.circular(PaydayRadius.sm)),
        child:LText('Still to save: ${money(t-f)} · ${due.difference(DateTime.now()).inDays} days',style:TextStyle(fontWeight:FontWeight.w700))),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(dialog,true),child:LText('Keep this date')),
       FilledButton(onPressed:()=>Navigator.pop(dialog,false),child:LText('Choose another date'))]));
     if(keepDate!=true)return;
    }
    final success=await execute(()=>store.saveReserve(
     id:existing==null?null:val(existing,'id'),
     name:name.text,target:t,funded:f,due:hasDate?dayKey(due):'',startMonth:monthKey(start)));
    if(success&&c.mounted)Navigator.pop(c);
   },child:LText('Save goal')),
  );
 }
 Future<void> monthCloseForm(Map<String,List<RowData>> d)async{
  final current=list(d,'month_closes').firstWhere((r)=>st(r,'month')==month,orElse:()=>{});
  final closedNow=val(current,'entries_ok')==1&&val(current,'balance_ok')==1;
  final nextMonth=DateTime(selected.year,selected.month+1);
  final l=Ledger(d);
  // A closed month is read-only: a summary and Reopen, never a second close.
  if(closedNow){
   final kept=l.cashCarriedInto(monthKey(nextMonth));
   await sheet('${localizedMonth(selected,language)} is closed',(c,rebuild)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    ListTile(contentPadding:EdgeInsets.zero,leading:PaydayAppIcon(Icons.savings_outlined),title:LText('Saved'),trailing:LText(money(val(current,'extra')))),
    ListTile(contentPadding:EdgeInsets.zero,leading:PaydayAppIcon(Icons.payments_outlined),title:LText('Kept as cash for ${monthLabel(nextMonth)}'),trailing:LText(money(kept))),
    SizedBox(height:8),
    LText('To change these amounts, reopen the month.',style:TextStyle(color:muted,fontSize:PaydayType.caption)),
    SizedBox(height:8),
    OutlinedButton(onPressed:()async{
     final reopened=await execute(()=>store.reopenMonth(month));if(reopened&&c.mounted)Navigator.pop(c);
    },child:LText('Reopen month')),
   ]));
   return;
  }
  var checked=false,balanced=false;
  // Everything left from the month: unspent budget and unplanned cash alike.
  final left=balanceFor(d,month).available;
  final unspentTotal=l.unspentBudgets(month).values.fold<int>(0,(a,b)=>a+b);
  final extraLeft=left>0?left:0;
  var choice='all'; // all · part · none
  final save=TextEditingController(text:inputNumber(extraLeft));
  final currentMonth=DateTime(DateTime.now().year,DateTime.now().month);
  int saving(){return choice=='all'?extraLeft:choice=='none'?0:(amount(save,allowZero:true)??-1);}
  await sheet('Close ${monthLabel(selected)}',(c,rebuild)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   CheckboxListTile(value:checked,onChanged:(v)=>rebuild(()=>checked=v??false),title:LText('All transactions checked')),
   CheckboxListTile(value:balanced,onChanged:(v)=>rebuild(()=>balanced=v??false),title:LText('Cash balance checked')),
   SizedBox(height:8),
   if(left>0)...[
    LText('Extra money left: ${money(left)}',style:TextStyle(fontWeight:FontWeight.w800,fontSize:PaydayType.sectionTitle,color:ink)),
    if(unspentTotal>0)LText('Includes ${money(unspentTotal)} of unspent budget.',style:TextStyle(color:muted,fontSize:PaydayType.caption)),
    SizedBox(height:4),
    RadioGroup<String>(groupValue:choice,onChanged:(v){if(v!=null)rebuild(()=>choice=v);},child:Column(children:[
     RadioListTile<String>(value:'all',title:LText('Save it all')),
     RadioListTile<String>(value:'part',title:LText('Save part, keep the rest as cash')),
     RadioListTile<String>(value:'none',title:LText('Keep it all as cash for ${monthLabel(nextMonth)}')),
    ])),
    if(choice=='part')field(save,'Amount to save (${currencyLabel(currency,language)})',number:true,onChanged:(_)=>rebuild((){})),
    Builder(builder:(_){
     final n=saving();
     if(n<0||n>extraLeft)return SizedBox.shrink();
     return Padding(padding:EdgeInsets.symmetric(vertical:8),child:LText('Saved: ${money(n)} · Cash for ${monthLabel(nextMonth)}: ${money(left-n)}',
      style:TextStyle(color:jade,fontWeight:FontWeight.w700)));
    }),
   ] else if(left<0)
    Padding(padding:EdgeInsets.symmetric(vertical:8),child:LText('This month ended ${money(-left)} short. The gap carries into ${monthLabel(nextMonth)}.',style:TextStyle(color:danger,fontWeight:FontWeight.w700)))
   else LText('No extra money left this month.'),
   SizedBox(height:8),
   SizedBox(width:double.infinity,child:FilledButton(onPressed:()async{
    if(!selected.isBefore(currentMonth))return inputError('Wait until the month ends before closing it.');
    if(!checked||!balanced)return inputError('Tick both checks before closing the month.');
    final n=saving();
    if(n<0||n>extraLeft)return inputError('The amount to save must be between 0 and the extra money left.');
    final ok=await execute(()=>store.saveMonthClose(month,entriesOk:true,balanceOk:true,extra:n,
     openingBalance:val(current,'opening_balance'),carryToNext:const {},cashCarry:left-n));
    if(ok&&c.mounted)Navigator.pop(c);
   },child:LText('Confirm month close'))),
  ]));
 }
 Future<void> settingsForm(Map<String,List<RowData>> d)async{
  int setting(String key,int fallback)=>int.tryParse(st(list(d,'settings').firstWhere((x)=>st(x,'key')==key,orElse:()=>{}),'value'))??fallback;
  await openSettingsPage((_)=>MoneySettingsPage(currency:currency,buffer:setting('buffer',defaultBufferCents),openingSavings:setting('opening_savings',0),
   onSave:(buffer,savings)=>execute(()=>store.saveMoneySettings(buffer:buffer,openingSavings:savings))));
 }
}
