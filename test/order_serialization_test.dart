import 'package:flutter_test/flutter_test.dart';

import 'package:aquago/models/container_ledger.dart';
import 'package:aquago/models/order.dart';
import 'package:aquago/models/product.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;

void main() {
  group('Order Firestore mapping', () {
    test('round trips the current schema including timeline and proof', () {
      final createdAt = DateTime(2026, 4, 12, 9);
      final deliveredAt = DateTime(2026, 4, 12, 11);
      final order =
          Order(
              id: 'AG-0042',
              customerId: 'customer-1',
              customerName: 'Customer One',
              phone: '09171234567',
              address: '12 Sample Street',
              product: kProducts.first,
              quantity: 3,
              payment: PaymentMethod.cash,
              schedule: 'Today, 11:00 AM - 1:00 PM',
              createdAt: createdAt,
              scheduledStart: DateTime(2026, 4, 12, 11),
              status: OrderStatus.delivered,
              riderId: 'rider-1',
              rider: 'Rider One',
              unitPrice: 27,
              deliveryFee: 10,
              proof: DeliveryProof(
                photoPath: null,
                hasPhoto: true,
                receivedBy: 'Receiver',
                deliveredAt: deliveredAt,
                cashCollected: true,
                gallonsReturned: 2,
                note: 'Left at the door',
              ),
            )
            ..timeline[OrderStatus.pending] = createdAt
            ..timeline[OrderStatus.accepted] = createdAt.add(
              const Duration(minutes: 5),
            )
            ..timeline[OrderStatus.delivered] = deliveredAt;

      final restored = Order.fromMap(order.toMap());

      expect(restored.id, order.id);
      expect(restored.customerUid, order.customerUid);
      expect(restored.riderUid, order.riderUid);
      expect(restored.product.id, order.product.id);
      expect(restored.quantity, 3);
      expect(restored.unitPrice, 27);
      expect(restored.deliveryFee, 10);
      expect(restored.status, OrderStatus.delivered);
      expect(restored.scheduledStart, order.scheduledStart);
      expect(restored.timeline, order.timeline);
      expect(restored.proof?.receivedBy, 'Receiver');
      expect(restored.proof?.deliveredAt, deliveredAt);
      expect(restored.proof?.hasPhoto, isTrue);
      expect(restored.proof?.photoPath, isNull);
    });

    test('reads older JSON-shaped documents and snake-case status values', () {
      final createdAt = DateTime(2026, 4, 10, 8);
      final order = Order.fromMap({
        'id': 'AG-0008',
        'customerId': 'customer-old',
        'riderId': 'rider-old',
        'customerName': 'Old Customer',
        'phone': '09170000000',
        'address': 'Old address',
        'product': kProducts.first.toJson(),
        'quantity': 2,
        'payment': 'gcash',
        'schedule': 'Today',
        'createdAt': createdAt.toIso8601String(),
        'status': 'out_for_delivery',
        'timeline': {'pending': createdAt.toIso8601String()},
      });

      expect(order.customerUid, 'customer-old');
      expect(order.riderUid, 'rider-old');
      expect(order.status, OrderStatus.outForDelivery);
      expect(order.timeline[OrderStatus.pending], createdAt);
      expect(order.unitPrice, kProducts.first.price);
    });

    test('defaults absent optional fields for legacy documents', () {
      final order = Order.fromMap({
        'id': 'AG-0001',
        'customerName': 'Legacy Customer',
        'phone': '',
        'address': 'Legacy address',
        'productIndex': 0,
        'quantity': 1,
        'payment': 'cash',
        'schedule': 'Today',
      });

      expect(order.status, OrderStatus.pending);
      expect(order.customerUid, isNull);
      expect(order.riderUid, isNull);
      expect(order.rider, isNull);
      expect(order.proof, isNull);
      expect(order.timeline, isEmpty);
      expect(order.unitPrice, kProducts.first.price);
      expect(order.deliveryFee, kDeliveryFee);
    });

    test('round trips a deliveryLocation GeoPoint', () {
      final order = Order(
        id: 'AG-0043',
        customerName: 'Pinned Customer',
        phone: '',
        address: 'Pinned address',
        product: kProducts.first,
        quantity: 1,
        payment: PaymentMethod.cash,
        schedule: 'Today',
        createdAt: DateTime(2026, 4, 12),
        deliveryLat: 7.0731,
        deliveryLng: 125.6128,
      );

      final map = order.toMap();
      expect(map['deliveryLocation'], isA<GeoPoint>());
      final restored = Order.fromMap(map);
      expect(restored.hasDeliveryPin, isTrue);
      expect(restored.deliveryLat, 7.0731);
      expect(restored.deliveryLng, 125.6128);
    });

    test('orders without a pin remain valid', () {
      final order = Order(
        id: 'AG-0044',
        customerName: 'No Pin',
        phone: '',
        address: 'Address only',
        product: kProducts.first,
        quantity: 1,
        payment: PaymentMethod.cash,
        schedule: 'Today',
        createdAt: DateTime(2026, 4, 12),
      );

      final map = order.toMap();
      expect(map.containsKey('deliveryLocation'), isFalse);
      expect(Order.fromMap(map).hasDeliveryPin, isFalse);
    });
  });

  group('Order items', () {
    Order mixedOrder() => Order(
      id: 'AG-0100',
      customerName: 'Ana',
      phone: '09170000000',
      address: 'Somewhere',
      items: [
        OrderItem(product: kProducts[0], quantity: 3, unitPrice: 25),
        OrderItem(product: kProducts[2], quantity: 1, unitPrice: 150),
      ],
      payment: PaymentMethod.cash,
      schedule: 'Today',
      createdAt: DateTime(2026, 12, 12),
      containerOption: ContainerOption.borrow,
      deliveryFee: 0,
    );

    test('totals come from the lines', () {
      final order = mixedOrder();
      expect(order.quantity, 4);
      expect(order.refillQuantity, 3);
      expect(order.sellQuantity, 1);
      expect(order.subtotal, 3 * 25 + 150);
      expect(order.itemLabel, '3 × ${kProducts[0].name}, 1 × ${kProducts[2].name}');
    });

    test('round trips items and writes the totals rules check', () {
      final map = mixedOrder().toMap();
      expect(map['quantity'], 4);
      expect(map['refillQuantity'], 3);
      expect(map['sellQuantity'], 1);
      expect(map['productIndex'], 0);
      expect((map['items'] as List).length, 2);
      final restored = Order.fromMap(map);
      expect(restored.items.map((item) => item.product.id), [
        kProducts[0].id,
        kProducts[2].id,
      ]);
      expect(restored.items.last.containerMode, ContainerMode.sell);
      expect(restored.items.last.unitPrice, 150);
      expect(restored.subtotal, 225);
    });

    test('a legacy single-product order reads as one line', () {
      Order legacy(int index, String? option) => Order.fromMap({
        'id': 'AG-0001',
        'productIndex': index,
        'quantity': 2,
        'unitPrice': 30,
        'containerOption': ?option,
      });
      final refill = legacy(0, null);
      expect(refill.items.single.quantity, 2);
      expect(refill.refillQuantity, 2);
      expect(refill.sellQuantity, 0);
      expect(legacy(1, null).sellQuantity, 2);
      expect(legacy(1, 'borrow').refillQuantity, 2);
      expect(legacy(0, 'buy').sellQuantity, 2);
    });
  });

  group('Empty pickup', () {
    test('has no lines, charges only the fee, and round trips', () {
      final order = Order(
        id: 'AG-0200',
        customerName: 'Ana',
        phone: '',
        address: 'Somewhere',
        pickupQuantity: 3,
        deliveryFee: 20,
        payment: PaymentMethod.cash,
        schedule: 'Today',
        createdAt: DateTime(2026, 12, 12),
      );
      expect(order.isPickup, isTrue);
      expect(order.items, isEmpty);
      expect(order.quantity, 0);
      expect(order.total, 20);
      expect(order.itemLabel, 'Pick up 3 empties');
      expect(order.loadLabel, 'Pickup · 3 empties');

      final map = order.toMap();
      expect(map['kind'], 'pickup');
      expect(map['pickupQuantity'], 3);
      expect(map['items'], isEmpty);
      expect(map.containsKey('productIndex'), isFalse);
      expect(map.containsKey('containerOption'), isFalse);

      final restored = Order.fromMap(map);
      expect(restored.isPickup, isTrue);
      expect(restored.pickupQuantity, 3);
      expect(restored.items, isEmpty);
      expect(restored.total, 20);
    });

    test('a normal order is not a pickup', () {
      final order = Order.fromMap({'id': 'AG-1', 'productIndex': 0, 'quantity': 2});
      expect(order.isPickup, isFalse);
      expect(order.toMap().containsKey('kind'), isFalse);
    });
  });
}
