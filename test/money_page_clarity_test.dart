import 'navigation_test_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:payday_local/finance.dart';
import 'package:payday_local/main.dart';

void main() {
  for (final hasGoal in [false, true]) {
    testWidgets('Money shows the goal summary only when useful: $hasGoal', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final now = DateTime.now();
      final data = <String, List<RowData>>{
        'reserves': [
          if (hasGoal) {'id': 1, 'name': 'Emergency fund', 'target': 200000, 'funded': 0, 'due': '', 'start_month': monthKey(now)},
        ],
      };
      await tester.pumpWidget(MaterialApp(home: FinanceScreen(initialData: Future.value(data))));
      await tester.pumpAndSettle();
      await navigateTo(tester, 3);
      expect(find.byKey(const ValueKey('savings-hero')), findsOneWidget);
      expect(find.byKey(const ValueKey('savings-add')), findsOneWidget);
      expect(find.byKey(const ValueKey('savings-take')), findsOneWidget);
      expect(find.byKey(const ValueKey('goal-new')), findsOneWidget);
      expect(find.byKey(const ValueKey('goals-summary')), hasGoal ? findsOneWidget : findsNothing);
      expect(find.byKey(const ValueKey('reserves-help')), hasGoal ? findsOneWidget : findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
