import 'package:flutter_test/flutter_test.dart';

import 'package:aquago/models/container_ledger.dart';

CustomerContainerState customer({int held = 0, int own = 0}) =>
    CustomerContainerState(heldContainers: held, ownContainers: own);

StationContainerState station({
  int total = 100,
  int withCustomers = 10,
  int sold = 0,
  int lost = 0,
}) => StationContainerState(
  totalContainers: total,
  withCustomers: withCustomers,
  soldTotal: sold,
  lostTotal: lost,
);

/// Applies a delivery to both documents, as the delivery transaction does.
(CustomerContainerState, StationContainerState) deliver(
  CustomerContainerState c,
  StationContainerState s, {
  required ContainerOption option,
  required int delivered,
  int empties = 0,
}) {
  final effect = computeDeliveryEffect(
    option: option,
    containersDelivered: delivered,
    emptiesCollected: empties,
    customer: c,
  );
  return (c.afterDelivery(effect), s.afterDelivery(effect));
}

void main() {
  group('serialization', () {
    test('ContainerOption round-trips; unknown falls back to own', () {
      for (final option in ContainerOption.values) {
        expect(ContainerOption.fromJson(option.toJson()), option);
      }
      expect(ContainerOption.fromJson(null), ContainerOption.own);
      expect(ContainerOption.fromJson('x'), ContainerOption.own);
    });

    test('ContainerMode round-trips; unknown falls back to refill', () {
      for (final mode in ContainerMode.values) {
        expect(ContainerMode.fromJson(mode.toJson()), mode);
      }
      expect(ContainerMode.fromJson(null), ContainerMode.refill);
    });

    test('ContainerAdjustmentType round-trips; return is stored as "return"',
        () {
      for (final type in ContainerAdjustmentType.values) {
        expect(ContainerAdjustmentType.fromJson(type.toJson()), type);
      }
      expect(ContainerAdjustmentType.customerReturn.toJson(), 'return');
      expect(ContainerAdjustmentType.fromJson('mystery'), isNull);
    });
  });

  group('documents', () {
    test('customer held falls back to legacy gallons', () {
      final legacy = CustomerContainerState.fromDocument({'gallons': 3});
      expect(legacy.heldContainers, 3);
      final migrated = CustomerContainerState.fromDocument({
        'gallons': 3,
        'heldContainers': 1,
      });
      expect(migrated.heldContainers, 1);
      expect(CustomerContainerState.fromDocument(null).heldContainers, 0);
    });

    test('legacy customer keeps their gallons through the next delivery', () {
      final legacy = CustomerContainerState.fromDocument({'gallons': 3});
      final (after, _) = deliver(
        legacy,
        station(),
        option: ContainerOption.borrow,
        delivered: 2,
        empties: 2,
      );
      expect(after.heldContainers, 3);
    });
  });

  group('option helpers', () {
    test('an order with no refill items is buy', () {
      expect(
        resolveOrderContainerOption(
          refillQuantity: 0,
          requested: ContainerOption.borrow,
          heldContainers: 4,
        ),
        ContainerOption.buy,
      );
    });

    test('refill items default to borrow only when the customer holds some',
        () {
      expect(defaultRefillOption(heldContainers: 2), ContainerOption.borrow);
      expect(defaultRefillOption(heldContainers: 0), ContainerOption.own);
      expect(
        resolveOrderContainerOption(
          refillQuantity: 2,
          requested: null,
          heldContainers: 2,
        ),
        ContainerOption.borrow,
      );
    });

    test('refill items never resolve to buy; an explicit choice wins', () {
      expect(
        resolveOrderContainerOption(
          refillQuantity: 1,
          requested: ContainerOption.buy,
          heldContainers: 0,
        ),
        ContainerOption.own,
      );
      expect(
        resolveOrderContainerOption(
          refillQuantity: 1,
          requested: ContainerOption.own,
          heldContainers: 5,
        ),
        ContainerOption.own,
      );
    });

    test('expectedEmpties = min(held, delivered)', () {
      expect(expectedEmpties(heldContainers: 2, containersDelivered: 5), 2);
      expect(expectedEmpties(heldContainers: 5, containersDelivered: 2), 2);
      expect(expectedEmpties(heldContainers: 3, containersDelivered: 3), 3);
      expect(expectedEmpties(heldContainers: 0, containersDelivered: 4), 0);
    });
  });

  group('deliveries (spec examples)', () {
    test('own N=3: nothing changes', () {
      final (c, s) = deliver(
        customer(held: 5),
        station(),
        option: ContainerOption.own,
        delivered: 3,
      );
      expect(c.heldContainers, 5);
      expect(s.totalContainers, 100);
      expect(s.withCustomers, 10);
      expect(s.soldTotal, 0);
    });

    test('borrow, held 0, N=2, E=0: held 2', () {
      final (c, s) = deliver(
        customer(held: 0),
        station(withCustomers: 10),
        option: ContainerOption.borrow,
        delivered: 2,
      );
      expect(c.heldContainers, 2);
      expect(s.withCustomers, 12);
      expect(s.totalContainers, 100);
    });

    test('borrow, held 2, N=2, E=2: held stays 2', () {
      final (c, s) = deliver(
        customer(held: 2),
        station(),
        option: ContainerOption.borrow,
        delivered: 2,
        empties: 2,
      );
      expect(c.heldContainers, 2);
      expect(s.withCustomers, 10);
    });

    test('borrow, held 2, N=2, E=1: held 3', () {
      final (c, s) = deliver(
        customer(held: 2),
        station(),
        option: ContainerOption.borrow,
        delivered: 2,
        empties: 1,
      );
      expect(c.heldContainers, 3);
      expect(s.withCustomers, 11);
    });

    test('borrow, held 2, N=3, E=2: held 3', () {
      final (c, s) = deliver(
        customer(held: 2),
        station(),
        option: ContainerOption.borrow,
        delivered: 3,
        empties: 2,
      );
      expect(c.heldContainers, 3);
      expect(s.withCustomers, 11);
    });

    test('buy N=1: total -1, soldTotal +1, ownContainers +1', () {
      final (c, s) = deliver(
        customer(held: 1, own: 0),
        station(total: 50, sold: 4),
        option: ContainerOption.buy,
        delivered: 1,
      );
      expect(s.totalContainers, 49);
      expect(s.soldTotal, 5);
      expect(c.ownContainers, 1);
      expect(c.heldContainers, 1);
      expect(s.withCustomers, 10);
    });

    test('buy is recorded even when station stock is short', () {
      final (_, s) = deliver(
        customer(),
        station(total: 0, withCustomers: 0),
        option: ContainerOption.buy,
        delivered: 2,
      );
      expect(s.totalContainers, -2);
      expect(s.available, -2);
    });
  });

  group('orders with several items', () {
    (CustomerContainerState, StationContainerState) deliverOrder(
      CustomerContainerState c,
      StationContainerState s, {
      required ContainerOption refillOption,
      required int refill,
      int empties = 0,
      int sold = 0,
    }) {
      final effect = computeOrderDeliveryEffect(
        refillOption: refillOption,
        refillDelivered: refill,
        emptiesCollected: empties,
        containersSold: sold,
        customer: c,
      );
      return (c.afterDelivery(effect), s.afterDelivery(effect));
    }

    test('3 borrowed refills (2 empties back) + 1 new container', () {
      final (c, s) = deliverOrder(
        customer(held: 2, own: 0),
        station(total: 50, withCustomers: 2, sold: 0),
        refillOption: ContainerOption.borrow,
        refill: 3,
        empties: 2,
        sold: 1,
      );
      expect(c.heldContainers, 3);
      expect(c.ownContainers, 1);
      expect(s.withCustomers, 3);
      expect(s.totalContainers, 49);
      expect(s.soldTotal, 1);
    });

    test('own refills + new containers: only the sale counts', () {
      final (c, s) = deliverOrder(
        customer(held: 1),
        station(total: 20, withCustomers: 1),
        refillOption: ContainerOption.own,
        refill: 4,
        sold: 2,
      );
      expect(c.heldContainers, 1);
      expect(c.ownContainers, 2);
      expect(s.totalContainers, 18);
      expect(s.soldTotal, 2);
    });

    test('empties are refused when nothing is borrowed', () {
      expect(
        () => deliverOrder(
          customer(held: 3),
          station(),
          refillOption: ContainerOption.own,
          refill: 2,
          empties: 1,
        ),
        throwsA(isA<ContainerLedgerException>()),
      );
      expect(
        () => deliverOrder(
          customer(held: 3),
          station(),
          refillOption: ContainerOption.borrow,
          refill: 0,
          empties: 1,
          sold: 1,
        ),
        throwsA(isA<ContainerLedgerException>()),
      );
    });

    test('an order must deliver something', () {
      expect(
        () => deliverOrder(
          customer(),
          station(),
          refillOption: ContainerOption.own,
          refill: 0,
        ),
        throwsA(isA<ContainerLedgerException>()),
      );
    });
  });

  group('empty pickup', () {
    test('collecting 3 of 4 held returns them to the station', () {
      final c = customer(held: 4);
      final s = station(total: 30, withCustomers: 4);
      final effect = computePickupEffect(emptiesCollected: 3, customer: c);
      expect(c.afterDelivery(effect).heldContainers, 1);
      expect(s.afterDelivery(effect).withCustomers, 1);
      expect(s.afterDelivery(effect).totalContainers, 30);
      expect(s.afterDelivery(effect).soldTotal, s.soldTotal);
    });

    test('nothing ready: 0 collected changes nothing', () {
      final effect = computePickupEffect(
        emptiesCollected: 0,
        customer: customer(held: 2),
      );
      expect(effect.heldDelta, 0);
      expect(effect.soldDelta, 0);
    });

    test('cannot collect more than the customer holds', () {
      expect(
        () => computePickupEffect(emptiesCollected: 3, customer: customer(held: 2)),
        throwsA(isA<ContainerLedgerException>()),
      );
    });
  });

  group('delivery constraints', () {
    test('short return is allowed: the shortfall stays with the customer', () {
      final (c, _) = deliver(
        customer(held: 3),
        station(),
        option: ContainerOption.borrow,
        delivered: 2,
        empties: 0,
      );
      expect(c.heldContainers, 5);
    });

    test('collecting exactly held + delivered is allowed', () {
      final (c, _) = deliver(
        customer(held: 2),
        station(),
        option: ContainerOption.borrow,
        delivered: 3,
        empties: 5,
      );
      expect(c.heldContainers, 0);
    });

    test('collecting more than held + delivered throws', () {
      expect(
        () => deliver(
          customer(held: 3),
          station(),
          option: ContainerOption.borrow,
          delivered: 2,
          empties: 6,
        ),
        throwsA(isA<ContainerLedgerException>()),
      );
    });

    test('zero delivered or negative empties throws', () {
      expect(
        () => deliver(
          customer(),
          station(),
          option: ContainerOption.borrow,
          delivered: 0,
        ),
        throwsA(isA<ContainerLedgerException>()),
      );
      expect(
        () => deliver(
          customer(),
          station(),
          option: ContainerOption.borrow,
          delivered: 1,
          empties: -1,
        ),
        throwsA(isA<ContainerLedgerException>()),
      );
    });

    test('own and buy collect no station empties', () {
      for (final option in [ContainerOption.own, ContainerOption.buy]) {
        expect(
          () => deliver(
            customer(held: 4),
            station(),
            option: option,
            delivered: 2,
            empties: 1,
          ),
          throwsA(isA<ContainerLedgerException>()),
        );
      }
    });
  });

  group('two deliveries completing at the same moment', () {
    // The delivery transaction reads both documents and commits absolute
    // values; Firestore retries the loser against the winner's result.
    // Applying the effects one after the other is therefore the outcome,
    // in either order.
    test('both are applied to the station, in either order', () {
      final start = station(total: 50, withCustomers: 20, sold: 1);
      final a = computeDeliveryEffect(
        option: ContainerOption.borrow,
        containersDelivered: 2,
        emptiesCollected: 1,
        customer: customer(held: 2),
      );
      final b = computeDeliveryEffect(
        option: ContainerOption.buy,
        containersDelivered: 3,
        emptiesCollected: 0,
        customer: customer(held: 0),
      );

      final ab = start.afterDelivery(a).afterDelivery(b);
      final ba = start.afterDelivery(b).afterDelivery(a);
      for (final result in [ab, ba]) {
        expect(result.withCustomers, 21);
        expect(result.totalContainers, 47);
        expect(result.soldTotal, 4);
      }
    });

    test('two deliveries to the same customer both count', () {
      var c = customer(held: 2);
      var s = station(withCustomers: 2);
      (c, s) = deliver(c, s,
          option: ContainerOption.borrow, delivered: 2, empties: 1);
      // The retried transaction re-reads held = 3.
      (c, s) = deliver(c, s,
          option: ContainerOption.borrow, delivered: 1, empties: 0);
      expect(c.heldContainers, 4);
      expect(s.withCustomers, 4);
    });
  });

  group('adjustments', () {
    AdjustmentLedgerEffect adjust(
      ContainerAdjustmentType type,
      int quantity, {
      StationContainerState? s,
      CustomerContainerState? c,
      bool increase = true,
      bool openingRecorded = false,
    }) => computeAdjustmentEffect(
      type: type,
      quantity: quantity,
      station: s ?? station(),
      customer: c,
      increase: increase,
      openingRecorded: openingRecorded,
    );

    test('loss 1 for a customer holding 3: held 2, total -1, lostTotal +1',
        () {
      final c = customer(held: 3);
      final s = station(total: 40, withCustomers: 3, lost: 0);
      final effect = adjust(ContainerAdjustmentType.loss, 1, s: s, c: c);
      expect(c.afterAdjustment(effect).heldContainers, 2);
      final after = s.afterAdjustment(effect);
      expect(after.totalContainers, 39);
      expect(after.lostTotal, 1);
      expect(after.withCustomers, 2);
      expect(after.available, 37); // unchanged
    });

    test('damage behaves like loss', () {
      final c = customer(held: 3);
      final loss = adjust(ContainerAdjustmentType.loss, 2, c: c);
      final damage = adjust(ContainerAdjustmentType.damage, 2, c: c);
      expect(damage.heldDelta, loss.heldDelta);
      expect(damage.totalDelta, loss.totalDelta);
      expect(damage.lostDelta, loss.lostDelta);
    });

    test('return: held -n, withCustomers -n, total unchanged', () {
      final c = customer(held: 3);
      final s = station(total: 40, withCustomers: 3);
      final effect =
          adjust(ContainerAdjustmentType.customerReturn, 3, s: s, c: c);
      expect(c.afterAdjustment(effect).heldContainers, 0);
      final after = s.afterAdjustment(effect);
      expect(after.withCustomers, 0);
      expect(after.totalContainers, 40);
      expect(after.available, 40);
    });

    test('loss, damage and return cannot exceed what the customer holds', () {
      for (final type in [
        ContainerAdjustmentType.loss,
        ContainerAdjustmentType.damage,
        ContainerAdjustmentType.customerReturn,
      ]) {
        expect(
          () => adjust(type, 4, c: customer(held: 3)),
          throwsA(isA<ContainerLedgerException>()),
        );
        expect(
          () => adjust(type, 1),
          throwsA(isA<ContainerLedgerException>()),
          reason: '$type needs a customer',
        );
      }
    });

    test('purchase: total +n only', () {
      final s = station(total: 10, withCustomers: 4);
      final after =
          s.afterAdjustment(adjust(ContainerAdjustmentType.purchase, 5, s: s));
      expect(after.totalContainers, 15);
      expect(after.withCustomers, 4);
      expect(after.available, 11);
    });

    test('opening sets the total and leaves withCustomers alone', () {
      final s = station(total: 7, withCustomers: 12);
      final effect = adjust(ContainerAdjustmentType.opening, 30, s: s);
      final after = s.afterAdjustment(effect);
      expect(after.totalContainers, 30);
      expect(after.withCustomers, 12);
      expect(after.available, 18);
    });

    test('opening is recorded once and covers containers customers hold', () {
      expect(
        () => adjust(ContainerAdjustmentType.opening, 30,
            openingRecorded: true),
        throwsA(isA<ContainerLedgerException>()),
      );
      expect(
        () => adjust(ContainerAdjustmentType.opening, 5,
            s: station(withCustomers: 6)),
        throwsA(isA<ContainerLedgerException>()),
      );
    });

    test('opening and purchase are not for a customer', () {
      for (final type in [
        ContainerAdjustmentType.opening,
        ContainerAdjustmentType.purchase,
      ]) {
        expect(
          () => adjust(type, 1, c: customer(held: 1)),
          throwsA(isA<ContainerLedgerException>()),
        );
      }
    });

    test('customer correction moves held and withCustomers together', () {
      final c = customer(held: 2);
      final s = station(total: 20, withCustomers: 2);
      final up = adjust(ContainerAdjustmentType.correction, 3, s: s, c: c);
      expect(c.afterAdjustment(up).heldContainers, 5);
      expect(s.afterAdjustment(up).withCustomers, 5);
      expect(s.afterAdjustment(up).totalContainers, 20);

      final down = adjust(ContainerAdjustmentType.correction, 2,
          s: s, c: c, increase: false);
      expect(c.afterAdjustment(down).heldContainers, 0);
      expect(s.afterAdjustment(down).withCustomers, 0);

      expect(
        () => adjust(ContainerAdjustmentType.correction, 3,
            s: s, c: c, increase: false),
        throwsA(isA<ContainerLedgerException>()),
      );
    });

    test('station correction moves total only, never below stock', () {
      final s = station(total: 20, withCustomers: 15);
      final up = adjust(ContainerAdjustmentType.correction, 4, s: s);
      expect(s.afterAdjustment(up).totalContainers, 24);
      expect(s.afterAdjustment(up).withCustomers, 15);

      final down = adjust(ContainerAdjustmentType.correction, 5,
          s: s, increase: false);
      expect(s.afterAdjustment(down).totalContainers, 15);

      expect(
        () => adjust(ContainerAdjustmentType.correction, 6,
            s: s, increase: false),
        throwsA(isA<ContainerLedgerException>()),
      );
    });

    test('zero quantity throws', () {
      expect(
        () => adjust(ContainerAdjustmentType.purchase, 0),
        throwsA(isA<ContainerLedgerException>()),
      );
    });
  });

  group('overdue', () {
    final now = DateTime(2026, 12, 12, 12);

    test('more than overdueDays without movement is overdue', () {
      expect(
        isContainerOverdue(
          heldContainers: 2,
          lastContainerAt: now.subtract(const Duration(days: 15)),
          now: now,
          overdueDays: 14,
        ),
        isTrue,
      );
    });

    test('exactly overdueDays is not yet overdue', () {
      expect(
        isContainerOverdue(
          heldContainers: 2,
          lastContainerAt: now.subtract(const Duration(days: 14)),
          now: now,
          overdueDays: 14,
        ),
        isFalse,
      );
    });

    test('holding nothing is never overdue; no movement on record is', () {
      expect(
        isContainerOverdue(
          heldContainers: 0,
          lastContainerAt: null,
          now: now,
          overdueDays: 14,
        ),
        isFalse,
      );
      expect(
        isContainerOverdue(
          heldContainers: 1,
          lastContainerAt: null,
          now: now,
          overdueDays: 14,
        ),
        isTrue,
      );
    });
  });
}
