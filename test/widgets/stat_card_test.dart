import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:aquago/widgets/stat_card.dart';

void main() {
  testWidgets('stat value is on the right of its label', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 280,
            child: StatCard(
              icon: Icons.receipt_long_outlined,
              label: 'Orders today',
              value: '42',
            ),
          ),
        ),
      ),
    );

    final label = tester.getRect(find.text('Orders today'));
    final value = tester.getRect(find.text('42'));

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
                  icon: Icons.payments_outlined,
                  label: 'Sales today',
                  value: '100',
                ),
                StatCard(
                  icon: Icons.hourglass_bottom_rounded,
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

    expect(salesValue.top, closeTo(pendingValue.top, 0.1));
    expect(tester.takeException(), isNull);
  });
}
