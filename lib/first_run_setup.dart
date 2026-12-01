// First-run setup: the plan a new user builds in the wizard, and the rules that
// check it. Pure Dart so the screens stay thin and everything here is unit tested.
// All amounts are integer centimes.
import 'finance.dart';
import 'pay_cycle.dart';

export 'finance.dart' show defaultBufferCents;

/// The three starter goals a fresh database comes with (name -> target).
const seededGoals = <String, int>{'Emergency fund': 2000000, 'Holiday': 1500000, 'New computer': 1500000};

/// True on a phone with nothing of the user's own in it and no earlier welcome.
/// The untouched starter goals do not count as the user's data.
bool looksFreshInstall(Map<String, List<Map<String, Object?>>> d) {
  List<Map<String, Object?>> rows(String t) => d[t] ?? const [];
  if (rows('settings').any((r) => r['key'] == 'onboarding_done')) return false;
  if (!['transactions', 'budgets', 'goals', 'bills', 'reserve_movements'].every((t) => rows(t).isEmpty)) return false;
  return rows('reserves').every((r) =>
      seededGoals[r['name']] == (r['target'] as num?)?.toInt() && ((r['funded'] as num?)?.toInt() ?? 0) == 0 && (r['due'] ?? '') == '');
}

/// A bill the wizard can offer: stored code, English name (translated when saved), category.
const setupBillKinds = <(String, String, String)>[
  ('RENT', 'Rent', 'Housing'),
  ('POWER', 'Electricity & water', 'Utilities'),
  ('PHONE', 'Phone', 'Utilities'),
  ('NET', 'Internet', 'Utilities'),
];

class SetupBill {
  const SetupBill({required this.code, required this.name, required this.category, required this.amount, required this.day});
  final String code, name, category;
  final int amount, day;

  /// The next date this bill falls on, today included. Short months use their last day.
  DateTime dueFrom(DateTime today) {
    DateTime inMonth(int offset) {
      final last = DateTime(today.year, today.month + offset + 1, 0).day;
      return DateTime(today.year, today.month + offset, day > last ? last : day);
    }

    final here = inMonth(0);
    return here.isBefore(DateTime(today.year, today.month, today.day)) ? inMonth(1) : here;
  }
}

class FirstRunSetup {
  const FirstRunSetup({
    this.income,
    this.salaryReceived = false,
    this.salaryDate,
    this.payday,
    this.monthlySaving,
    this.goalName,
    this.goalTarget,
    this.cash,
    this.bank,
    this.buffer,
    this.openingSavings,
    this.bills = const [],
  });

  /// Planned monthly income. Becomes the "Income plan" budget of this month.
  final int? income;

  /// The salary already arrived this month: also logs it as one Income transaction,
  /// so Home counts it. Only meaningful with an income.
  final bool salaryReceived;

  /// The day the salary arrived: this month, today at the latest. Null means today.
  /// Only meaningful with [salaryReceived].
  final DateTime? salaryDate;
  final PaydayRule? payday;

  /// Monthly saving. Becomes the "Savings goal" budget of this month.
  final int? monthlySaving;

  /// A first goal (no due date). Name and target come together.
  final String? goalName;
  final int? goalTarget;

  /// Balances now. Either one above zero turns Cash and Bank tracking on.
  final int? cash, bank;
  final int? buffer, openingSavings;
  final List<SetupBill> bills;

  /// True when finishing must log the salary as income.
  bool get logsSalary => salaryReceived && (income ?? 0) > 0;

  bool get hasWallets => (cash ?? 0) > 0 || (bank ?? 0) > 0;
  bool get hasMoneySettings => buffer != null || openingSavings != null;

  /// Nothing was chosen: finishing writes only the "setup done" flag.
  bool get isEmpty =>
      income == null && payday == null && monthlySaving == null && goalName == null && !hasWallets && !hasMoneySettings && bills.isEmpty;

  /// What is left to spend this month once saving, bills due this month and the
  /// buffer are set aside. Same formula as Home once the salary is logged. Null until the person says
  /// the salary already arrived: before that Home shows 0, so the summary shows no figure at all.
  int? safeToSpend(DateTime today) {
    final planned = income;
    if (planned == null || !logsSalary) return null;
    final thisMonth = bills.where((b) => b.dueFrom(today).month == today.month).fold<int>(0, (n, b) => n + b.amount);
    // Home only starts counting once the income is higher than the bills still ahead.
    if (planned <= thisMonth) return null;
    return freeAfterPlan(
        income: planned,
        expenses: 0,
        transferredOut: 0,
        transferredIn: 0,
        unpaidBills: thisMonth,
        savingsGap: monthlySaving ?? 0,
        reserves: 0,
        buffer: buffer ?? defaultBufferCents);
  }

  /// A message (English, translated by the screen) when the plan cannot be saved, else null.
  String? check({DateTime? today}) {
    const badAmount = 'Enter a valid positive amount.';
    bool bad(int? v) => v != null && !validMoney(v);
    bool badZero(int? v) => v != null && (v < 0 || v > 100000000000);
    if (bad(income)) return badAmount;
    final arrived = salaryDate;
    if (salaryReceived && arrived != null) {
      final now = today ?? DateTime.now();
      final day = DateTime(arrived.year, arrived.month, arrived.day);
      if (day.isAfter(DateTime(now.year, now.month, now.day)) || day.year != now.year || day.month != now.month) {
        return 'Choose a salary date in this month, not in the future.';
      }
    }
    final saving = monthlySaving;
    if (saving != null) {
      if (!validMoney(saving)) return badAmount;
      final planned = income;
      if (planned == null) return 'Add your monthly income first, or skip this step.';
      final result = checkBudgetAssignment(
          rows: [
            {'month': 'new', 'category': 'Income plan', 'amount': planned}
          ],
          month: 'new',
          category: 'Savings goal',
          proposed: saving);
      if (!result.allowed) return result.message;
    }
    if ((goalName == null) != (goalTarget == null) || (goalName != null && goalName!.trim().isEmpty)) {
      return 'Give your goal a name and a target.';
    }
    if (bad(goalTarget)) return badAmount;
    if (badZero(cash) || badZero(bank) || badZero(buffer) || badZero(openingSavings)) return 'Enter a valid amount of zero or more.';
    final p = payday;
    if (p != null && (p.day < 0 || p.day > 31)) return 'Choose a day between 1 and 31.';
    final codes = <String>{};
    for (final b in bills) {
      if (!validMoney(b.amount) || b.day < 1 || b.day > 31 || b.name.trim().isEmpty || !codes.add(b.code)) {
        return 'Check the amount and due day of each bill.';
      }
    }
    return null;
  }
}

/// Every fixed message the wizard shows; a test keeps them all translated.
const setupMessages = <String>[
  'Next', 'Skip', 'Back', 'Step {0} of {1}', 'Get started', 'Start using Payday',
  'Your currency', 'Pick the currency you use. You can change it later in Settings.',
  'What do you earn each month?', 'Your salary and any regular income. Payday uses it to plan your month.',
  'When does your salary arrive?', 'Your month will run from one payday to the next.',
  'How much do you want to save each month?', 'Payday sets this aside first, so it never mixes with your spending money.',
  'Monthly saving ({0})', '{0} of your income', 'A first goal (optional)', 'Goal name', 'Total target ({0})',
  'What do you have right now?', 'Cash in your pocket and money in the bank. Payday tracks them from these amounts.',
  'Cash you have now ({0})', 'Money in the bank now ({0})', 'Cash buffer ({0})', 'Money you keep untouched for surprises.',
  'Savings you already have ({0})', 'Money already put aside, outside your daily accounts.',
  'Any bills coming up?', 'Tap the ones you pay every month. Payday reminds you and keeps their money aside.',
  'Rent', 'Electricity & water', 'Phone', 'Internet', 'Amount ({0})', 'Due day (1-31)',
  'Here is your plan', 'Check it, then start. Nothing is saved until you tap the button.',
  'Monthly income', 'Salary day', 'Day {0}', 'Last day of the month', 'Monthly saving', 'First goal', 'Cash', 'Bank',
  'Cash buffer', 'Savings you already have', 'Bills', 'Safe to spend this month', 'After saving, bills and your cash buffer.',
  'Nothing set yet. You can fill everything in later.', 'Which day is payday?', 'If payday falls on a weekend',
  'Paid the Friday before', 'Paid the Monday after', 'Keep the date', 'Next payday: {0}',
  'Add your monthly income first, or skip this step.', 'Give your goal a name and a target.',
  'Check the amount and due day of each bill.', 'Choose a day between 1 and 31.',
  'Enter a valid positive amount.', 'Enter a valid amount of zero or more.', 'Language', 'Currency',
  'Welcome to Payday.', 'My salary has already arrived this month', "Payday will add it to this month's income.", 'Salary arrived on',
  'received on {0}', 'Choose a salary date in this month, not in the future.',
];
