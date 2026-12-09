import 'package:flutter/material.dart';
import 'canvas_icons.dart';
import 'category_icon.dart';
import 'design_tokens.dart';
import 'spec_icon_data.dart';

/// Paints one icon from the design-system spec (`@payday_category_icons`):
/// 24-unit grid, 1.75 stroke, round caps and joins, one saffron accent detail.
///
/// [accent] null draws the icon in one colour: accent fills become a soft tint
/// of [ink] and accent strokes use [ink]. Use that for app chrome, where saffron
/// stays reserved for the add button.
class SpecIconPainter extends CustomPainter {
  const SpecIconPainter(this.id, {required this.ink, this.accent, this.mirror = false});
  final String id;
  final Color ink;
  final Color? accent;
  final bool mirror;

  static final _paths = <String, Path>{};
  static Path _path(String d) => _paths.putIfAbsent(d, () => parseCanvasPath(d));

  @override
  void paint(Canvas canvas, Size size) {
    final parts = paydaySpecIcons[id];
    if (parts == null) return;
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    if (mirror) { canvas.translate(24, 0); canvas.scale(-1, 1); }
    final tint = ink.withValues(alpha: ink.a * .32);
    Color? colour(String code, {required bool fill}) => switch (code) {
      'i' => ink,
      // Navy that must stay dark when it sits on the saffron (check mark, warning sign).
      'k' => accent == null ? ink : PaydayColors.ink,
      'a' => accent ?? (fill ? tint : ink),
      _ => null,
    };
    for (final (d, kind, width) in parts) {
      final path = _path(d);
      final fill = colour(kind[0], fill: true);
      final stroke = colour(kind[1], fill: false);
      if (fill != null) canvas.drawPath(path, Paint()..color = fill..style = PaintingStyle.fill);
      if (stroke != null) {
        final paint = Paint()..color = stroke..style = PaintingStyle.stroke..strokeWidth = width
          ..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
        canvas.drawPath(kind.endsWith('d') ? _dashed(path, 3, 3) : path, paint);
      }
    }
    canvas.restore();
  }

  static Path _dashed(Path source, double on, double off) {
    final out = Path();
    for (final metric in source.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += on + off) {
        out.addPath(metric.extractPath(at, (at + on).clamp(0, metric.length)), Offset.zero);
      }
    }
    return out;
  }

  @override
  bool shouldRepaint(covariant SpecIconPainter old) =>
      old.id != id || old.ink != ink || old.accent != accent || old.mirror != mirror;
}

/// Ink and accent for the current theme. Dark mode keeps the warm accent but
/// lifts it to the lighter copper so it reads on the dark discs.
Color specIconInk(bool dark) => dark ? PaydayColors.darkIcon : PaydayColors.ink;
Color specIconAccent(bool dark) => dark ? PaydayColors.darkCopper : PaydayColors.saffron;

/// Spec icon for an app icon, or null to keep the app's existing drawing.
/// Directional controls (back, chevrons, close) and the add button keep theirs:
/// the spec versions are decorated badges, not controls, and don't mirror for Arabic.
String? specIconForIcon(IconData icon) => _specByIcon[icon];
// IconData overrides ==, so this map cannot be const.
final _specByIcon = <IconData, String>{
  Icons.space_dashboard_outlined: 'home', Icons.space_dashboard: 'home',
  Icons.receipt_long_outlined: 'records', Icons.receipt_long: 'records',
  Icons.pie_chart_outline: 'budgets',
  Icons.savings_outlined: 'money', Icons.savings: 'money',
  Icons.notifications_none: 'bell',
  Icons.settings_outlined: 'settings',
  Icons.search: 'search',
  Icons.calendar_today_outlined: 'calendar', Icons.today: 'calendar', Icons.event_outlined: 'calendar',
  Icons.bar_chart_rounded: 'chart',
  Icons.check_circle_outline: 'check',
  Icons.edit_outlined: 'edit',
  Icons.delete_outline: 'delete',
  Icons.lock_outline: 'lock',
  Icons.fingerprint: 'fingerprint',
  Icons.ios_share: 'export',
  Icons.info_outline: 'info',
  Icons.error_outline: 'warning', Icons.warning_amber_outlined: 'warning',
  Icons.star_outline: 'star',
  Icons.key_outlined: 'key', Icons.vpn_key_outlined: 'key',
  Icons.local_atm_outlined: 'cash',
  Icons.storefront_outlined: 'hanout',
};

/// Words that point to one of the spec's Moroccan categories (English, French,
/// Arabic, darija). Checked before the general glyph so "Hanout" gets the shop
/// front, not the generic basket.
const _specWords = <String, List<String>>{
  'hanout': ['hanout', 'hanut', 'épicier', 'epicier', 'carnet', 'حانوت', 'بقال', 'مول الحانوت'],
  'fuel': ['fuel', 'petrol', 'essence', 'gasoil', 'diesel', 'carburant', 'بنزين', 'غازوال', 'وقود'],
  'petit-taxi': ['taxi', 'طاكسي', 'تاكسي'],
  'internet': ['internet', 'wifi', 'wi-fi', 'adsl', 'fibre', 'إنترنت', 'انترنت'],
  'phone': ['phone', ' mobile', 'téléphone', 'telephone', 'recharge', 'maroc telecom', 'inwi', 'هاتف', 'تعبئة'],
  'cafe': ['café', 'cafe', 'coffee', 'قهوة', 'مقهى'],
  'pharmacy': ['pharma', 'médicament', 'medicament', 'صيدلية', 'دواء'],
  'clothes': ['cloth', 'vêtement', 'vetement', 'ملابس', 'حوايج'],
  'charity': ['charity', 'sadaqa', 'sadaka', 'zakat', 'don ', 'dons', 'صدقة', 'زكاة', 'تبرع'],
  'ramadan': ['ramadan', 'ramadhan', 'رمضان'],
  'aid-adha': [' aïd', ' aid al', ' aid el', 'adha', ' eid', 'mouton', 'kebch', ' عيد', 'أضحى', 'الأضحى', 'حولي', 'كبش'],
  'back-to-school': ['rentrée', 'rentree', 'back to school', 'fournitures', 'الدخول المدرسي'],
  'summer': ['summer', ' été', 'plage', 'beach', 'صيف', 'بحر'],
  'daret': ['daret', ' dart ', 'دارت'],
  'kridi': ['kridi', 'كريدي', 'سلف'],
  'bank': ['bank', 'banque', 'بنك', 'البنك'],
  'transfer': ['transfer', 'virement', 'تحويل'],
};

/// Glyphs from the app's own matching that have a spec equivalent.
const _fromGlyph = <String, String>{
  'housing': 'rent', 'utilities': 'utilities', 'groceries': 'groceries', 'transport': 'petit-taxi',
  'health': 'pharmacy', 'family': 'family', 'eating out': 'eating-out', 'shopping': 'clothes',
  'subscriptions': 'subscriptions', 'debt payment': 'kridi', 'income': 'salary', 'salary': 'salary',
  'income plan': 'salary', 'reserve': 'savings-goal', 'savings': 'savings-goal', 'savings goal': 'savings-goal',
  'gifts': 'gifts', 'other income': 'cash', 'other': 'other', 'education': 'education', 'travel': 'travel',
};

/// Spec icon for a category name, or null when the spec has no equivalent
/// (leisure, pets, freelance, business, unknown names): those keep the app's glyph.
String? specIconForCategory(String name) {
  final n = ' ${name.trim().toLowerCase()} ';
  for (final entry in _specWords.entries) {
    if (entry.value.any(n.contains)) return entry.key;
  }
  return _fromGlyph[categoryGlyph(name)];
}
