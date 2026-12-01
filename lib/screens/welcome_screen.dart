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
          LanguageSlider(language: widget.preferences.language,
              onChanged: (v) => widget.onPreferences(widget.preferences.copyWith(language: v))),
          const SizedBox(height: 12),
          Expanded(child: SingleChildScrollView(child: Column(children: [
            const SizedBox(height: 8),
            const PaydayMark(size: 84),
            const SizedBox(height: 18),
            LText('Payday', style: TextStyle(fontFamily: 'Bricolage', fontSize: 40, fontWeight: FontWeight.w800,
                color: dark ? PaydayColors.darkPrimary : PaydayColors.emerald)),
            const SizedBox(height: 6),
            // Two lines are always reserved, so the logo and slogan sit in the same place in every language.
            ConstrainedBox(constraints: const BoxConstraints(minHeight: 56), child: Align(alignment: Alignment.topCenter,
                child: LText(paydaySlogan, textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant)))),
            const SizedBox(height: 16),
            PaydayPanel(child: Column(children: [
              point(Icons.lock_outline, 'Your data stays on this phone. No account needed.', scheme, dark),
              point(Icons.pie_chart_outline, 'Plan your month in minutes. No more wondering where it went.', scheme, dark),
              point(Icons.beach_access_outlined, 'Set money aside for Eid, Ramadan and back-to-school, with no stress.', scheme, dark),
            ])),
          ]))),
          const SizedBox(height: 12),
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

/// Three languages on one lane: tap a name or drag the highlight to slide between them.
/// Fixed left-to-right order (English, العربية, Français) so it never jumps when the page flips.
class LanguageSlider extends StatelessWidget {
  const LanguageSlider({super.key, required this.language, required this.onChanged});
  final String language;
  final ValueChanged<String> onChanged;
  static const options = [('en', 'English'), ('ar', 'العربية'), ('fr', 'Français')];
  static const _height = 44.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final index = options.indexWhere((o) => o.$1 == language).clamp(0, 2);
    return Directionality(textDirection: TextDirection.ltr, child: Semantics(
      container: true, label: 'Language',
      child: LayoutBuilder(builder: (context, box) {
        final width = (box.maxWidth < 330.0 ? box.maxWidth : 330.0);
        final slot = width / options.length;
        void pick(double dx) {
          final i = (dx / slot).floor().clamp(0, options.length - 1);
          if (options[i].$1 != language) onChanged(options[i].$1);
        }
        return Center(child: GestureDetector(
          key: const ValueKey('welcome-language-slider'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => pick(d.localPosition.dx),
          onHorizontalDragStart: (d) => pick(d.localPosition.dx),
          onHorizontalDragUpdate: (d) => pick(d.localPosition.dx),
          child: Container(
            width: width, height: _height,
            decoration: BoxDecoration(
              color: dark ? PaydayControl.fillDark : PaydayControl.fillLight,
              borderRadius: BorderRadius.circular(_height / 2)),
            child: Stack(children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic,
                left: slot * index, top: 4, bottom: 4, width: slot,
                child: DecoratedBox(decoration: BoxDecoration(
                  color: scheme.primary, borderRadius: BorderRadius.circular(_height / 2 - 4)))),
              Row(children: [
                for (final o in options)
                  Expanded(child: Semantics(
                    button: true, selected: o.$1 == language, label: o.$2,
                    child: ExcludeSemantics(child: Center(child: AnimatedDefaultTextStyle(
                      key: ValueKey('welcome-${o.$1}'),
                      duration: const Duration(milliseconds: 220),
                      style: TextStyle(
                        fontFamily: o.$1 == 'ar' ? 'PlexArabic' : 'DMSans',
                        fontWeight: FontWeight.w700, fontSize: PaydayType.small,
                        color: o.$1 == language ? scheme.onPrimary : scheme.onSurface),
                      child: Text(o.$2, maxLines: 1, overflow: TextOverflow.ellipsis)))))),
              ]),
            ]),
          )));
      })));
  }
}
