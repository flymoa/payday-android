// First open: a welcome page, then the guided setup wizard (setup_wizard.dart).
// Shown once, only on a phone with no records of its own yet.
// ignore_for_file: invalid_use_of_protected_member
part of '../main.dart';

class WelcomeFlow extends StatefulWidget {
  const WelcomeFlow({super.key, required this.preferences, required this.onPreferences, required this.onFinish, required this.onRestore, this.today});
  final AppPreferences preferences;
  final Future<void> Function(AppPreferences) onPreferences;
  final Future<void> Function(FirstRunSetup) onFinish;
  final Future<void> Function() onRestore;
  final DateTime? today;
  @override
  State<WelcomeFlow> createState() => _WelcomeFlowState();
}

class _WelcomeFlowState extends State<WelcomeFlow> {
  var started = false;
  var busy = false;

  Widget point(IconData icon, String text, ColorScheme scheme, bool dark) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Container(width: 36, height: 36,
            decoration: BoxDecoration(color: dark ? PaydayColors.darkIconDisc : PaydayColors.mintTint, borderRadius: BorderRadius.circular(PaydayRadius.md)),
            child: Center(child: PaydayAppIcon(icon, size: 19))),
        const SizedBox(width: 12),
        Expanded(child: LText(text, style: TextStyle(fontWeight: FontWeight.w600, color: scheme.onSurface))),
      ]));

  @override
  Widget build(BuildContext context) {
    if (started) {
      return SetupWizard(
          preferences: widget.preferences,
          onPreferences: widget.onPreferences,
          onFinish: widget.onFinish,
          today: widget.today,
          onLeave: () => setState(() => started = false));
    }
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(body: SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
        child: Column(children: [
          Expanded(child: Center(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const PaydayMark(size: 96),
            const SizedBox(height: 18),
            LText('Payday', style: TextStyle(fontFamily: 'Bricolage', fontSize: 40, fontWeight: FontWeight.w800,
                color: dark ? PaydayColors.darkPrimary : PaydayColors.emerald)),
            const SizedBox(height: 6),
            LText(paydaySlogan, textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant)),
            const SizedBox(height: 28),
            PaydayPanel(child: Column(children: [
              point(Icons.lock_outline, 'Your money stays on this phone. No account.', scheme, dark),
              point(Icons.pie_chart_outline, 'Give every dirham a job before the month starts.', scheme, dark),
              point(Icons.beach_access_outlined, 'Put money aside for Eid, Ramadan and the rentrée.', scheme, dark),
            ])),
          ])))),
          SizedBox(width: double.infinity, child: FilledButton(key: const ValueKey('welcome-start'),
              onPressed: () => setState(() => started = true), child: LText('Get started'))),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(key: const ValueKey('welcome-restore'),
              onPressed: busy ? null : widget.onRestore, icon: const PaydayAppIcon(Icons.file_open), label: LText('Restore a backup'))),
        ]))));
  }
}

extension _Welcome on _FinanceState {
  /// A phone with nothing recorded and no welcome shown before.
  bool firstRun(Map<String, List<RowData>> d) => looksFreshInstall(d);

  Widget welcomeFlow() => WelcomeFlow(
        preferences: widget.preferences,
        onPreferences: (p) async {
          await widget.onPreferencesChanged?.call(p);
        },
        onRestore: () async {
          await importBackup();
          final d = await store.snapshot();
          if (mounted && !firstRun(d)) {
            await store.setSetting('onboarding_done', '1');
            setState(() => welcome = false);
          }
        },
        onFinish: (setup) async {
          // One database transaction: the whole plan, then the "setup done" flag.
          final ok = await execute(() => store.applyFirstRunSetup(setup), saved: 'Welcome to Payday.');
          if (!ok || !mounted) return;
          setState(() => welcome = false);
          unawaited(runRepeatingBills());
        },
      );
}
