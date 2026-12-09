import 'package:flutter/material.dart';
import 'design_tokens.dart';
import 'spec_icons.dart';

/// Thin zellige band from the design system: royal blue with saffron and sky
/// triangles on a 16-unit repeat. Cultural and milestone moments only
/// (Ramadan, Aïd al-Adha, a funded goal). Never behind balances, rows or
/// budget bars: Home, Records and Budgets stay flat.
class ZelligeStrip extends StatelessWidget {
  const ZelligeStrip({super.key, this.height = 6});
  final double height;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
      child: ClipRRect(
          borderRadius: BorderRadius.circular(PaydayRadius.sm),
          child: SizedBox(height: height, width: double.infinity,
              child: CustomPaint(painter: const _ZelligePainter()))));
}

class _ZelligePainter extends CustomPainter {
  const _ZelligePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = PaydayColors.emerald);
    final saffron = Paint()..color = PaydayColors.saffron;
    final sky = Paint()..color = PaydayColors.sand;
    for (var x = 0.0; x < size.width + 16; x += 16) {
      // Saffron hangs from the top edge, sky rises from the bottom between them.
      canvas.drawPath(Path()..moveTo(x + 3, 0)..lineTo(x + 13, 0)..lineTo(x + 8, h)..close(), saffron);
      canvas.drawPath(Path()..moveTo(x - 3, h)..lineTo(x + 3, h)..lineTo(x, h * .45)..close(), sky);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Ramadan and Aïd al-Adha goals, by name in any app language (the season
/// presets fill the name in the user's language).
bool isSeasonalGoal(String name) => const {'ramadan', 'aid-adha'}.contains(specIconForCategory(name));
