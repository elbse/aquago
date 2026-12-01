import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:aquago/widgets/stat_card.dart';

void main() {
  testWidgets('stat label sits beside its icon and value is on the right', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 280,
            child: StatCard(
              icon: LucideIcons.receiptText,
              label: 'Orders today',
              value: '42',
            ),
          ),
        ),
      ),
    );

    final icon = tester.getRect(find.byType(Icon));
    final label = tester.getRect(find.text('Orders today'));
    final value = tester.getRect(find.text('42'));

    expect(label.left, greaterThan(icon.right));
    expect(value.center.dx, greaterThan(label.center.dx));
    expect(tester.takeException(), isNull);
  });

  testWidgets('stat values stay aligned when labels wrap differently', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: StatGrid(
              cards: [
                StatCard(
                  icon: LucideIcons.banknote,
                  label: 'Sales today',
                  value: '100',
                ),
                StatCard(
                  icon: LucideIcons.hourglass,
                  label: 'Pending',
                  value: '5',
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final salesValue = tester.getRect(find.text('100'));
    final pendingValue = tester.getRect(find.text('5'));
    final valueAreas = find.byWidgetPredicate(
      (widget) => widget is SizedBox && widget.height == 32,
    );
    final salesArea = tester.getRect(valueAreas.at(0));
    final pendingArea = tester.getRect(valueAreas.at(1));

    expect(salesValue.top, closeTo(pendingValue.top, 0.1));
    expect(salesArea.right - salesValue.right, closeTo(0, 0.1));
    expect(pendingArea.right - pendingValue.right, closeTo(0, 0.1));
    expect(tester.takeException(), isNull);
  });
}
