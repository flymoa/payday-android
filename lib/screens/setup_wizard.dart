// First-run setup wizard: one question per screen, so a new user builds their
// money plan (income, payday, saving, balances, bills) before the first month.
// Nothing is written until the last button; every optional step can be skipped.
// ignore_for_file: invalid_use_of_protected_member
part of '../main.dart';

class SetupWizard extends StatefulWidget {
  const SetupWizard({super.key, required this.preferences, required this.onPreferences, required this.onFinish, required this.onLeave, this.today});
  final AppPreferences preferences;
  final Future<void> Function(AppPreferences) onPreferences;
  final Future<void> Function(FirstRunSetup) onFinish;

  /// Back pressed on the first question: return to the welcome page.
  final VoidCallback onLeave;
  final DateTime? today;
  @override
  State<SetupWizard> createState() => _SetupWizardState();
}

class _SetupWizardState extends State<SetupWizard> {
  static const stepCount = 7;
  static const (int, int) optionalSteps = (1, 5);
  static const billDefaultDays = {'RENT': '1', 'POWER': '10', 'PHONE': '5', 'NET': '5'};

  var step = 0;
  var busy = false;
  String? error;
  var rule = const PaydayRule();
  var salaryArrived = false;

  /// The day the salary arrived; null means today.
  DateTime? salaryDate;

  /// Optional steps the person confirmed with Next. Skipped ones stay out of the plan.
  final confirmed = <int>{};
  final income = TextEditingController();
  final saving = TextEditingController();
  final goalName = TextEditingController();
  final goalTarget = TextEditingController();
  final cash = TextEditingController();
  final bank = TextEditingController();
  final buffer = TextEditingController();
  final savings = TextEditingController();
  final chosenBills = <String>{};
  final billAmount = <String, TextEditingController>{for (final k in setupBillKinds) k.$1: TextEditingController()};
  final billDay = <String, TextEditingController>{for (final k in setupBillKinds) k.$1: TextEditingController(text: billDefaultDays[k.$1])};

  @override
  void dispose() {
    for (final c in [income, saving, goalName, goalTarget, cash, bank, buffer, savings, ...billAmount.values, ...billDay.values]) {
      c.dispose();
    }
    super.dispose();
  }

  String get language => widget.preferences.language;
  String get currency => widget.preferences.currency;
  DateTime get today => widget.today ?? DateTime.now();
  bool get optional => step >= optionalSteps.$1 && step <= optionalSteps.$2;
  String tx(String message) => translateMessage(message, language);

  /// A message with {0} replaced by the currency, translated as a whole.
  String withCurrency(String template) => translateMessage(template.replaceAll('{0}', currencyLabel(currency, language)), language);

  /// The plan made of the confirmed steps in [steps]; [ok] is false when a typed amount is not a valid number.
  ({FirstRunSetup plan, bool ok}) collect(Set<int> steps) {
    var ok = true;
    int? cents(TextEditingController c, {bool zero = false}) {
      final text = c.text.trim();
      if (text.isEmpty) return null;
      final v = parseMoneyCents(text, allowZero: zero);
      if (v == null) ok = false;
      return v;
    }

    final bills = <SetupBill>[];
    if (steps.contains(5)) {
      for (final kind in setupBillKinds.where((k) => chosenBills.contains(k.$1))) {
        final amount = cents(billAmount[kind.$1]!);
        final day = int.tryParse(normalizeDigits(billDay[kind.$1]!.text).trim());
        if (amount == null || day == null || day < 1 || day > 31) {
          ok = false;
          continue;
        }
        bills.add(SetupBill(code: kind.$1, name: tx(kind.$2), category: kind.$3, amount: amount, day: day));
      }
    }
    final name = goalName.text.trim();
    final target = steps.contains(3) ? cents(goalTarget) : null;
    final hasGoal = steps.contains(3) && (name.isNotEmpty || target != null);
    final planIncome = steps.contains(1) ? cents(income) : null;
    final plan = FirstRunSetup(
      income: planIncome,
      salaryReceived: planIncome != null && salaryArrived,
      salaryDate: planIncome != null && salaryArrived ? salaryDate : null,
      payday: steps.contains(2) ? rule : null,
      monthlySaving: steps.contains(3) ? cents(saving) : null,
      goalName: hasGoal && name.isNotEmpty ? name : null,
      goalTarget: hasGoal ? target : null,
      cash: steps.contains(4) ? cents(cash, zero: true) : null,
      bank: steps.contains(4) ? cents(bank, zero: true) : null,
      buffer: steps.contains(4) ? cents(buffer, zero: true) : null,
      openingSavings: steps.contains(4) ? cents(savings, zero: true) : null,
      bills: bills,
    );
    return (plan: plan, ok: ok);
  }

  /// Why the plan cannot take the step just answered, or null.
  String? problemWith(int answered) {
    final r = collect({...confirmed, answered});
    if (!r.ok) {
      return switch (answered) {
        4 => 'Enter a valid amount of zero or more.',
        5 => 'Check the amount and due day of each bill.',
        _ => 'Enter a valid positive amount.',
      };
    }
    return r.plan.check(today: today);
  }

  void go(int to) => setState(() {
        step = to;
        error = null;
      });

  void back() {
    if (busy) return;
    step == 0 ? widget.onLeave() : go(step - 1);
  }

  void skip() {
    confirmed.remove(step);
    go(step + 1);
  }

  Future<void> next() async {
    if (busy) return;
    if (step == stepCount - 1) return finish();
    if (optional) {
      final problem = problemWith(step);
      if (problem != null) return setState(() => error = problem);
      confirmed.add(step);
    }
    go(step + 1);
  }

  Future<void> finish() async {
    final plan = collect(confirmed).plan;
    final problem = plan.check(today: today);
    if (problem != null) return setState(() => error = problem);
    setState(() => busy = true);
    try {
      await widget.onFinish(plan);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  // ---- building blocks -------------------------------------------------------------------

  Widget heading(String title, String subtitle) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
        padding: const EdgeInsetsDirectional.only(bottom: PaydaySpace.xl),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          LText(title, style: const TextStyle(fontFamily: 'Bricolage', fontWeight: FontWeight.w800, fontSize: 28, height: 1.15)),
          const SizedBox(height: PaydaySpace.sm),
          LText(subtitle, style: TextStyle(fontSize: PaydayType.title, color: scheme.onSurfaceVariant)),
        ]));
  }

  Widget amountField(TextEditingController c, String label, {Key? key, String? helper, bool days = false, ValueChanged<String>? onChanged}) => Padding(
      padding: const EdgeInsets.only(bottom: PaydaySpace.md),
      child: TextField(
          key: key,
          controller: c,
          onChanged: onChanged ?? (_) => error == null ? null : setState(() => error = null),
          keyboardType: days ? TextInputType.number : const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label, helperText: helper, helperMaxLines: 3)));

  Widget textField(TextEditingController c, String label, {Key? key}) => Padding(
      padding: const EdgeInsets.only(bottom: PaydaySpace.md),
      child: TextField(key: key, controller: c, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: label)));

  Widget errorLine() => error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: PaydaySpace.sm),
          child: Semantics(
              liveRegion: true,
              child: Text(translateMessage(error!.replaceAll(' MAD', ' ${currencyLabel(currency, language)}'), language),
                  key: const ValueKey('welcome-error'), style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600))));

  Widget choice(String title, List<(String, String)> options, String current, ValueChanged<String> pick) => PaydayPanel(
      margin: const EdgeInsets.only(bottom: PaydaySpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        LText(title, style: const TextStyle(fontFamily: 'Bricolage', fontWeight: FontWeight.w800, fontSize: 17)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final o in options) PaydayPill(key: ValueKey('welcome-${o.$1}'), label: o.$2, selected: current == o.$1, onTap: () => pick(o.$1)),
        ]),
      ]));

  Widget dayCell(int value, String text, Key key) {
    final scheme = Theme.of(context).colorScheme;
    final selected = rule.day == value;
    return Semantics(
        selected: selected,
        button: true,
        child: Material(
            key: key,
            color: selected ? scheme.primary : Colors.transparent,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(PaydayRadius.md), side: BorderSide(color: selected ? scheme.primary : scheme.outlineVariant)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
                onTap: () => setState(() => rule = PaydayRule(day: value, weekend: rule.weekend)),
                child: SizedBox(
                    height: 48,
                    child: Center(
                        child: LText(text,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [FontFeature.tabularFigures()],
                                color: selected ? scheme.onPrimary : scheme.onSurface)))))));
  }

  // ---- steps -----------------------------------------------------------------------------

  Widget currencyStep() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading('Your currency', 'Pick the currency you use. You can change it later in Settings.'),
        choice('Currency', [for (final c in paydayCurrencies.keys) (c, c)], currency,
            (v) => widget.onPreferences(widget.preferences.copyWith(currency: v))),
      ]);

  Widget incomeStep() {
    // The switch only means something once a valid income is typed.
    final hasIncome = (parseMoneyCents(income.text.trim()) ?? 0) > 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      heading('What do you earn each month?', 'Your salary and any regular income. Payday uses it to plan your month.'),
      PaydayPanel(
          child: Column(children: [
        amountField(income, withCurrency('Income you expect each month ({0})'),
            key: const ValueKey('welcome-income'), onChanged: (_) => setState(() => error = null)),
        Row(children: [
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            LText('My salary has already arrived this month', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            LText("Payday will add it to this month's income.",
                style: TextStyle(fontSize: PaydayType.caption, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ])),
          const SizedBox(width: PaydaySpace.sm),
          Switch(
              key: const ValueKey('welcome-salary-arrived'),
              value: hasIncome && salaryArrived,
              onChanged: hasIncome ? (v) => setState(() => salaryArrived = v) : null),
        ]),
        if (hasIncome && salaryArrived) salaryDateRow(),
      ])),
      errorLine(),
    ]);
  }

  /// Which day this month the salary arrived (today by default, never in the future).
  Widget salaryDateRow() {
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime(today.year, today.month, today.day);
    final chosen = salaryDate ?? now;
    return Padding(
        padding: const EdgeInsets.only(top: PaydaySpace.sm),
        child: InkWell(
            key: const ValueKey('welcome-salary-date'),
            borderRadius: BorderRadius.circular(PaydayRadius.md),
            onTap: () async {
              final picked = await showDatePicker(
                  context: context, initialDate: chosen, firstDate: DateTime(now.year, now.month, 1), lastDate: now);
              if (picked != null && mounted) {
                setState(() {
                  salaryDate = picked;
                  error = null;
                });
              }
            },
            child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(children: [
                  Expanded(child: LText('Salary arrived on', style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600))),
                  const SizedBox(width: PaydaySpace.sm),
                  Flexible(
                      child: Text(localizedShortDay(chosen, language),
                          key: const ValueKey('welcome-salary-date-value'),
                          textAlign: TextAlign.end,
                          style: TextStyle(fontWeight: FontWeight.w700, color: scheme.primary))),
                  const SizedBox(width: PaydaySpace.xs),
                  PaydayAppIcon(Icons.calendar_today_outlined, size: 16, color: scheme.primary),
                ]))));
  }

  Widget paydayStep() {
    final scheme = Theme.of(context).colorScheme;
    final next = payCycleFor(today, rule).nextPayday;
    Widget label(String text) => Padding(
        padding: const EdgeInsetsDirectional.only(top: PaydaySpace.lg, bottom: PaydaySpace.sm),
        child: LText(text, style: TextStyle(fontWeight: FontWeight.w700, color: scheme.onSurfaceVariant)));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      heading('When does your salary arrive?', 'Your month will run from one payday to the next.'),
      PaydayPanel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        LText('Which day is payday?', style: TextStyle(fontWeight: FontWeight.w700, color: scheme.onSurfaceVariant)),
        const SizedBox(height: PaydaySpace.sm),
        LayoutBuilder(builder: (context, box) {
          final w = (box.maxWidth - 6 * PaydaySpace.xs) / 7;
          return Wrap(spacing: PaydaySpace.xs, runSpacing: PaydaySpace.xs, children: [
            for (var d = 1; d <= 31; d++) SizedBox(width: w, child: dayCell(d, '$d', ValueKey('welcome-payday-$d'))),
          ]);
        }),
        const SizedBox(height: PaydaySpace.xs),
        dayCell(0, 'Last day of the month', const ValueKey('welcome-payday-last')),
        label('If payday falls on a weekend'),
        Wrap(spacing: 8, runSpacing: 0, children: [
          for (final o in const [
            (WeekendRule.before, 'Paid the Friday before'),
            (WeekendRule.after, 'Paid the Monday after'),
            (WeekendRule.keep, 'Keep the date'),
          ])
            PaydayPill(
                key: ValueKey('welcome-weekend-${o.$1.name}'),
                label: o.$2,
                selected: rule.weekend == o.$1,
                onTap: () => setState(() => rule = PaydayRule(day: rule.day, weekend: o.$1))),
        ]),
        const SizedBox(height: PaydaySpace.md),
        LText('Next payday: ${localizedShortDay(next, language)}', style: const TextStyle(fontWeight: FontWeight.w700)),
      ])),
    ]);
  }

  Widget savingStep() {
    final scheme = Theme.of(context).colorScheme;
    final planned = parseMoneyCents(income.text), saved = parseMoneyCents(saving.text);
    final share = confirmed.contains(1) && planned != null && saved != null && saved <= planned ? (saved * 100 / planned).round() : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      heading('How much do you want to save each month?', 'Payday sets this aside first, so it never mixes with your spending money.'),
      PaydayPanel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        amountField(saving, withCurrency('Monthly saving ({0})'),
            key: const ValueKey('welcome-saving'), onChanged: (_) => setState(() => error = null)),
        if (share != null)
          Padding(
              padding: const EdgeInsets.only(bottom: PaydaySpace.sm),
              child: LText('$share% of your income', key: const ValueKey('welcome-saving-share'), style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700))),
      ])),
      const SizedBox(height: PaydaySpace.md),
      PaydayPanel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        LText('A first goal (optional)', style: const TextStyle(fontFamily: 'Bricolage', fontWeight: FontWeight.w800, fontSize: 17)),
        const SizedBox(height: PaydaySpace.md),
        textField(goalName, tx('Goal name'), key: const ValueKey('welcome-goal-name')),
        amountField(goalTarget, withCurrency('Total target ({0})'), key: const ValueKey('welcome-goal-target')),
      ])),
      errorLine(),
    ]);
  }

  Widget balancesStep() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading('What do you have right now?', 'Cash in your pocket and money in the bank. Payday tracks them from these amounts.'),
        PaydayPanel(
            child: Column(children: [
          amountField(cash, withCurrency('Cash you have now ({0})'), key: const ValueKey('welcome-cash')),
          amountField(bank, withCurrency('Money in the bank now ({0})'), key: const ValueKey('welcome-bank')),
        ])),
        const SizedBox(height: PaydaySpace.md),
        PaydayPanel(
            child: Column(children: [
          amountField(buffer, withCurrency('Cash buffer ({0})'), key: const ValueKey('welcome-buffer'), helper: tx('Money you keep untouched for surprises.')),
          amountField(savings, withCurrency('Savings you already have ({0})'),
              key: const ValueKey('welcome-savings'), helper: tx('Money already put aside, outside your daily accounts.')),
        ])),
        errorLine(),
      ]);

  Widget billsStep() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading('Any bills coming up?', 'Tap the ones you pay every month. Payday reminds you and keeps their money aside.'),
        Wrap(spacing: 8, runSpacing: 0, children: [
          for (final k in setupBillKinds)
            PaydayPill(
                key: ValueKey('welcome-bill-${k.$1}'),
                label: k.$2,
                icon: chosenBills.contains(k.$1) ? Icons.check : null,
                selected: chosenBills.contains(k.$1),
                onTap: () => setState(() {
                      error = null;
                      chosenBills.contains(k.$1) ? chosenBills.remove(k.$1) : chosenBills.add(k.$1);
                    })),
        ]),
        for (final k in setupBillKinds.where((k) => chosenBills.contains(k.$1)))
          PaydayPanel(
              margin: const EdgeInsets.only(top: PaydaySpace.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                LText(k.$2, style: const TextStyle(fontFamily: 'Bricolage', fontWeight: FontWeight.w800, fontSize: 17)),
                const SizedBox(height: PaydaySpace.md),
                amountField(billAmount[k.$1]!, withCurrency('Amount ({0})'), key: ValueKey('welcome-bill-amount-${k.$1}')),
                amountField(billDay[k.$1]!, tx('Due day (1-31)'), key: ValueKey('welcome-bill-day-${k.$1}'), days: true),
              ])),
        errorLine(),
      ]);

  Widget summaryStep() {
    final scheme = Theme.of(context).colorScheme;
    final plan = collect(confirmed).plan;
    String money(int cents) => localizedMoney(cents, currency, language);
    Widget row(String label, String value, {Key? key}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 5, child: LText(label, style: TextStyle(color: scheme.onSurfaceVariant))),
          const SizedBox(width: PaydaySpace.md),
          Expanded(flex: 6, child: Text(value, key: key, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()]))),
        ]));
    final p = plan.payday;
    final free = plan.safeToSpend(today);
    final rows = <Widget>[
      if (plan.income != null)
        row(
            'Monthly income',
            plan.logsSalary
                ? '${money(plan.income!)} · ${tx('received on {0}').replaceAll('{0}', localizedShortDay(plan.salaryDate ?? DateTime(today.year, today.month, today.day), language))}'
                : money(plan.income!)),
      if (p != null) row('Salary day', p.lastDay ? tx('Last day of the month') : tx('Day {0}').replaceAll('{0}', '${p.day}')),
      if (plan.monthlySaving != null)
        row('Monthly saving',
            plan.income == null ? money(plan.monthlySaving!) : '${money(plan.monthlySaving!)} · ${(plan.monthlySaving! * 100 / plan.income!).round()}%'),
      if (plan.goalName != null) row('First goal', '${plan.goalName} · ${money(plan.goalTarget!)}'),
      if (plan.cash != null && plan.cash! > 0) row('Cash', money(plan.cash!)),
      if (plan.bank != null && plan.bank! > 0) row('Bank', money(plan.bank!)),
      if (plan.buffer != null) row('Cash buffer', money(plan.buffer!)),
      if (plan.openingSavings != null && plan.openingSavings! > 0) row('Savings you already have', money(plan.openingSavings!)),
      for (final b in plan.bills) row('Bills', '${b.name} · ${money(b.amount)} · ${tx('Day {0}').replaceAll('{0}', '${b.day}')}'),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      heading('Here is your plan', 'Check it, then start. Nothing is saved until you tap the button.'),
      if (free != null)
        PaydayPanel(
            key: const ValueKey('welcome-safe'),
            margin: const EdgeInsets.only(bottom: PaydaySpace.md),
            color: PaydayColors.hero,
            borderColor: PaydayColors.hero,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              LText('Safe to spend this month', style: const TextStyle(color: PaydayColors.heroMuted, fontWeight: FontWeight.w700)),
              const SizedBox(height: PaydaySpace.xs),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(money(free), style: TextStyle(fontFamily: 'Bricolage', fontWeight: FontWeight.w800, fontSize: 34, color: free < 0 ? PaydayColors.heroOver : Colors.white))),
              const SizedBox(height: PaydaySpace.xs),
              LText('After saving, bills and your cash buffer.', style: const TextStyle(color: PaydayColors.heroMuted, fontSize: PaydayType.caption)),
            ])),
      PaydayPanel(
          child: rows.isEmpty
              ? LText('Nothing set yet. You can fill everything in later.', style: TextStyle(color: scheme.onSurfaceVariant))
              : Column(children: rows)),
      errorLine(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final body = switch (step) {
      0 => currencyStep(),
      1 => incomeStep(),
      2 => paydayStep(),
      3 => savingStep(),
      4 => balancesStep(),
      5 => billsStep(),
      _ => summaryStep(),
    };
    final last = step == stepCount - 1;
    return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) back();
        },
        child: Scaffold(
            body: SafeArea(
                child: Column(children: [
          Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(4, 4, 8, 0),
              child: Row(children: [
                IconButton(key: const ValueKey('welcome-back'), tooltip: tx('Back'), onPressed: busy ? null : back, icon: const PaydayAppIcon(Icons.arrow_back)),
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  LText('Step ${step + 1} of $stepCount', style: TextStyle(fontSize: PaydayType.caption, fontWeight: FontWeight.w700, color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  PaydayProgress(key: const ValueKey('welcome-progress'), value: (step + 1) / stepCount, height: 6),
                ])),
                const SizedBox(width: PaydaySpace.sm),
                if (optional) TextButton(key: const ValueKey('welcome-skip'), onPressed: busy ? null : skip, child: LText('Skip')) else const SizedBox(width: 8),
              ])),
          Expanded(child: SingleChildScrollView(padding: const EdgeInsetsDirectional.fromSTEB(20, 24, 20, 16), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, child: body)),
          Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 16),
              child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      key: ValueKey(last ? 'welcome-finish' : 'welcome-next'), onPressed: busy ? null : next, child: LText(last ? 'Start using Payday' : 'Next')))),
        ]))));
  }
}
