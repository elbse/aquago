import 'package:flutter_test/flutter_test.dart';

import 'package:aquago/models/dispatch_planner.dart';
import 'package:aquago/models/order.dart';
import 'package:aquago/models/product.dart';
import 'package:aquago/models/user_profile.dart';
import 'package:aquago/models/user_role.dart';

void main() {
  final createdAt = DateTime(2026, 6, 1, 8);

  UserProfile rider({
    String uid = 'rider-1',
    String name = 'Rider One',
    bool onDuty = true,
    bool active = true,
    String? vehicleType = 'motorcycle',
    int? capacity = 5,
  }) => UserProfile(
    uid: uid,
    name: name,
    email: '$uid@example.com',
    phone: '',
    address: '',
    role: UserRole.rider,
    createdAt: createdAt,
    onDuty: onDuty,
    active: active,
    vehicleType: vehicleType,
    capacityGallons: capacity,
  );

  Order order({
    required String id,
    required int quantity,
    required OrderStatus status,
    String? riderId,
    DateTime? created,
    DateTime? scheduledStart,
  }) => Order(
    id: id,
    customerName: 'Customer',
    phone: '',
    address: '',
    product: kProducts.first,
    quantity: quantity,
    payment: PaymentMethod.cash,
    schedule: '',
    createdAt: created ?? createdAt,
    scheduledStart: scheduledStart,
    status: status,
    riderId: riderId,
  );

  group('computeLoad', () {
    test('sums only out-for-delivery and staged orders', () {
      final load = computeLoad(rider(), [
        order(
          id: 'road',
          quantity: 4,
          status: OrderStatus.outForDelivery,
          riderId: 'rider-1',
        ),
        order(
          id: 'accepted',
          quantity: 2,
          status: OrderStatus.accepted,
          riderId: 'rider-1',
        ),
        order(
          id: 'preparing',
          quantity: 3,
          status: OrderStatus.preparing,
          riderId: 'rider-1',
        ),
        order(
          id: 'pending',
          quantity: 10,
          status: OrderStatus.pending,
          riderId: 'rider-1',
        ),
        order(
          id: 'delivered',
          quantity: 10,
          status: OrderStatus.delivered,
          riderId: 'rider-1',
        ),
        order(
          id: 'other-rider',
          quantity: 20,
          status: OrderStatus.preparing,
          riderId: 'rider-2',
        ),
      ]);

      expect(load.onTheRoad, 4);
      expect(load.nextTrip, 5);
      expect(load.remaining, 0);
    });

    test('remaining is null when capacity is unset', () {
      final load = computeLoad(rider(capacity: null), const []);

      expect(load.capacity, isNull);
      expect(load.remaining, isNull);
    });
  });

  group('fitFor', () {
    final request = order(
      id: 'requested',
      quantity: 3,
      status: OrderStatus.accepted,
    );

    test('returns each fit result', () {
      RiderLoad load({int? capacity = 5, int nextTrip = 2}) => RiderLoad(
        riderId: 'rider',
        riderName: 'Rider',
        vehicleType: 'motorcycle',
        capacity: capacity,
        onDuty: true,
        active: true,
        onTheRoad: 0,
        nextTrip: nextTrip,
        remaining: capacity == null ? null : capacity - nextTrip,
      );

      expect(fitFor(load(), request), AssignFit.fits);
      expect(fitFor(load(nextTrip: 3), request), AssignFit.overCapacity);
      expect(fitFor(load(capacity: null), request), AssignFit.capacityNotSet);
      expect(
        fitFor(
          load(capacity: 2),
          order(id: 'too-large', quantity: 3, status: OrderStatus.accepted),
        ),
        AssignFit.orderBiggerThanVehicle,
      );
    });
  });

  test('ranks active riders by duty, fit, load, and name', () {
    final requested = order(
      id: 'request',
      quantity: 3,
      status: OrderStatus.accepted,
    );
    final loads = [
      computeLoad(rider(uid: 'off-fit', name: 'Able', onDuty: false), const []),
      computeLoad(rider(uid: 'over', name: 'Ben', capacity: 4), [
        order(
          id: 'staged',
          quantity: 2,
          status: OrderStatus.preparing,
          riderId: 'over',
        ),
      ]),
      computeLoad(rider(uid: 'no-cap', name: 'Cara', capacity: null), const []),
      computeLoad(rider(uid: 'fits-z', name: 'Zed', capacity: 8), const []),
      computeLoad(rider(uid: 'fits-a', name: 'Ana', capacity: 8), const []),
      computeLoad(rider(uid: 'road-load', name: 'Aardvark', capacity: 8), [
        order(
          id: 'on-road',
          quantity: 1,
          status: OrderStatus.outForDelivery,
          riderId: 'road-load',
        ),
      ]),
      computeLoad(
        rider(uid: 'inactive', name: 'Inactive', active: false),
        const [],
      ),
    ];

    final ranked = rankRiders(loads, requested);

    expect(ranked.map((suggestion) => suggestion.load.riderId).toList(), [
      'fits-a',
      'fits-z',
      'road-load',
      'no-cap',
      'over',
      'off-fit',
    ]);
    expect(ranked.first.isSuggested, isTrue);
    expect(
      ranked.skip(1).every((suggestion) => !suggestion.isSuggested),
      isTrue,
    );
    expect(ranked.last.reason, contains('Off duty'));
    expect(ranked[3].fit, AssignFit.capacityNotSet);
    expect(ranked[4].reason, 'Over capacity: 5 of 4');
  });

  test(
    'demand summary counts unassigned active work and available capacity',
    () {
      final unassigned = [
        order(id: 'accepted', quantity: 4, status: OrderStatus.accepted),
        order(id: 'preparing', quantity: 3, status: OrderStatus.preparing),
        order(id: 'pending', quantity: 20, status: OrderStatus.pending),
        order(
          id: 'assigned',
          quantity: 20,
          status: OrderStatus.accepted,
          riderId: 'already-assigned',
        ),
      ];
      final loads = [
        computeLoad(rider(uid: 'r1', capacity: 5), [
          order(
            id: 'staged-1',
            quantity: 2,
            status: OrderStatus.preparing,
            riderId: 'r1',
          ),
        ]),
        computeLoad(rider(uid: 'r2', capacity: 10), [
          order(
            id: 'staged-2',
            quantity: 9,
            status: OrderStatus.accepted,
            riderId: 'r2',
          ),
        ]),
        computeLoad(rider(uid: 'r3', capacity: null), const []),
        computeLoad(
          rider(uid: 'off-duty', onDuty: false, capacity: 100),
          const [],
        ),
        computeLoad(
          rider(uid: 'inactive', active: false, capacity: 100),
          const [],
        ),
      ];

      final summary = demandVsCapacity(unassigned, loads);

      expect(summary.unassignedGallons, 7);
      expect(summary.availableCapacity, 4);
      expect(summary.shortBy, 3);
      expect(summary.ridersWithoutCapacity, 1);
    },
  );

  test(
    'urgency sorting prefers scheduled start and falls back to createdAt',
    () {
      final orders = [
        order(
          id: 'later',
          quantity: 1,
          status: OrderStatus.accepted,
          created: DateTime(2026, 6, 1, 7),
          scheduledStart: DateTime(2026, 6, 1, 11),
        ),
        order(
          id: 'old-order',
          quantity: 1,
          status: OrderStatus.accepted,
          created: DateTime(2026, 6, 1, 8),
        ),
        order(
          id: 'scheduled',
          quantity: 1,
          status: OrderStatus.accepted,
          created: DateTime(2026, 6, 1, 6),
          scheduledStart: DateTime(2026, 6, 1, 9),
        ),
      ];

      expect(sortByUrgency(orders).map((item) => item.id).toList(), [
        'old-order',
        'scheduled',
        'later',
      ]);
    },
  );

  test('an order larger than the vehicle capacity is identified', () {
    final suggestion = rankRiders([
      computeLoad(rider(capacity: 5), const []),
    ], order(id: 'large', quantity: 6, status: OrderStatus.accepted)).single;

    expect(suggestion.fit, AssignFit.orderBiggerThanVehicle);
    expect(suggestion.reason, 'Order too large: 6 of 5');
  });
}
