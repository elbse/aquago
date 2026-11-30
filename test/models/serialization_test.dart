import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aquago/models/customer.dart';
import 'package:aquago/models/order.dart';
import 'package:aquago/models/product.dart';
import 'package:aquago/models/user_profile.dart';
import 'package:aquago/models/user_role.dart';

void main() {
  group('Product serialization', () {
    test('round-trip toJson -> fromJson preserves all fields', () {
      const product = Product(
        id: 'water_refill',
        name: 'Water Refill',
        description: '5-gallon, your container',
        price: 25,
        icon: Icons.water_drop_rounded,
        active: true,
      );

      final json = product.toJson();
      final restored = Product.fromJson(json);

      expect(restored.id, product.id);
      expect(restored.name, product.name);
      expect(restored.description, product.description);
      expect(restored.price, product.price);
      expect(restored.icon, product.icon);
      expect(restored.active, product.active);
    });

    test('icon key lookup round-trips for all kIconLookup entries', () {
      for (final entry in kIconLookup.entries) {
        final json = {
          'icon': entry.key,
          'name': 'x',
          'description': 'x',
          'price': 10,
        };
        final product = Product.fromJson(json);
        expect(product.icon, entry.value);
        expect(iconKey(product.icon), entry.key);
      }
    });

    test('unknown icon key falls back to water_drop', () {
      final product = Product.fromJson({
        'icon': 'nonexistent_icon',
        'name': 'x',
        'description': 'x',
        'price': 10,
      });
      expect(product.icon, Icons.water_drop_rounded);
    });
  });

  group('Customer serialization', () {
    test('round-trip preserves all fields including lat/lng', () {
      final customer = Customer(
        id: 'cust_001',
        name: 'Maria Santos',
        phone: '0917 123 4567',
        address: 'Blk 5 Lot 3, Brgy. Mintal',
        orders: 12,
        balance: 0,
        gallons: 2,
        lat: 7.0731,
        lng: 125.6128,
      );

      final json = customer.toJson();
      final restored = Customer.fromJson(json);

      expect(restored.id, customer.id);
      expect(restored.name, customer.name);
      expect(restored.phone, customer.phone);
      expect(restored.address, customer.address);
      expect(restored.orders, customer.orders);
      expect(restored.balance, customer.balance);
      expect(restored.gallons, customer.gallons);
      expect(restored.lat, customer.lat);
      expect(restored.lng, customer.lng);
    });

    test('round-trip without lat/lng leaves them null', () {
      final customer = Customer(
        id: 'cust_002',
        name: 'Juan',
        phone: '0917000000',
        address: 'Somewhere',
        orders: 0,
        balance: 0,
        gallons: 0,
      );
      final json = customer.toJson();
      final restored = Customer.fromJson(json);
      expect(restored.lat, isNull);
      expect(restored.lng, isNull);
    });
  });

  group('DeliveryProof serialization', () {
    test('round-trip preserves all fields with photo path', () {
      final proof = DeliveryProof(
        photoPath: 'https://storage.googleapis.com/proof.jpg',
        receivedBy: 'Maria Santos',
        deliveredAt: DateTime(2026, 11, 28, 14, 30),
        cashCollected: true,
        gallonsReturned: 2,
        note: 'Left at gate',
      );

      final json = proof.toJson();
      final restored = DeliveryProof.fromJson(json);

      expect(restored.photoPath, proof.photoPath);
      expect(restored.receivedBy, proof.receivedBy);
      expect(restored.deliveredAt, proof.deliveredAt);
      expect(restored.cashCollected, proof.cashCollected);
      expect(restored.gallonsReturned, proof.gallonsReturned);
      expect(restored.note, proof.note);
    });

    test('round-trip with null photoPath', () {
      final proof = DeliveryProof(
        photoPath: null,
        receivedBy: 'Pedro',
        deliveredAt: DateTime(2026, 1, 1, 12),
        cashCollected: false,
        gallonsReturned: 0,
      );

      final json = proof.toJson();
      final restored = DeliveryProof.fromJson(json);

      expect(restored.photoPath, isNull);
      expect(restored.cashCollected, false);
    });
  });

  group('Order serialization', () {
    test('round-trip preserves all fields', () {
      const product = Product(
        id: 'water_refill',
        name: 'Water Refill',
        description: '5-gallon',
        price: 25,
        icon: Icons.water_drop_rounded,
      );

      final original = Order(
        id: 'AG-0001',
        customerName: 'Maria Santos',
        phone: '0917 123 4567',
        address: 'Blk 5 Lot 3, Brgy. Mintal',
        product: product,
        quantity: 2,
        payment: PaymentMethod.cash,
        schedule: 'Today, 2:00–4:00 PM',
        createdAt: DateTime(2026, 11, 28, 10),
        scheduledStart: DateTime(2026, 11, 28, 14),
        status: OrderStatus.preparing,
        rider: 'Ramon Garcia',
        customerId: 'uid_customer',
        riderId: 'uid_rider',
        notes: 'Leave at gate',
        lat: 7.0731,
        lng: 125.6128,
      )..seedTimeline();

      final json = original.toJson();
      final restored = Order.fromJson(json);

      expect(restored.id, original.id);
      expect(restored.customerName, original.customerName);
      expect(restored.phone, original.phone);
      expect(restored.address, original.address);
      expect(restored.product.name, original.product.name);
      expect(restored.quantity, original.quantity);
      expect(restored.payment, original.payment);
      expect(restored.schedule, original.schedule);
      expect(restored.createdAt, original.createdAt);
      expect(restored.scheduledStart, original.scheduledStart);
      expect(restored.status, original.status);
      expect(restored.rider, original.rider);
      expect(restored.customerId, original.customerId);
      expect(restored.riderId, original.riderId);
      expect(restored.notes, original.notes);
      expect(restored.lat, original.lat);
      expect(restored.lng, original.lng);
      expect(restored.deliveryFee, original.deliveryFee);
    });

    test('old orders without scheduledStart remain readable', () {
      final legacyJson = Order(
        id: 'AG-LEGACY',
        customerName: 'Customer',
        phone: '',
        address: '',
        product: kProducts.first,
        quantity: 1,
        payment: PaymentMethod.cash,
        schedule: 'Today',
        createdAt: DateTime(2026),
      ).toJson()..remove('scheduledStart');

      expect(Order.fromJson(legacyJson).scheduledStart, isNull);
    });

    test('round-trip with proof', () {
      const product = Product(
        id: 'water_refill',
        name: 'Water Refill',
        description: '5-gallon',
        price: 25,
        icon: Icons.water_drop_rounded,
      );
      final order = Order(
        id: 'AG-0002',
        customerName: 'Pedro',
        phone: '09280001111',
        address: 'Somewhere',
        product: product,
        quantity: 1,
        payment: PaymentMethod.gcash,
        schedule: 'Tomorrow',
        createdAt: DateTime(2026, 11, 28),
        status: OrderStatus.delivered,
        proof: DeliveryProof(
          photoPath: 'https://example.com/photo.jpg',
          receivedBy: 'Pedro',
          deliveredAt: DateTime(2026, 11, 28, 15),
          cashCollected: false,
          gallonsReturned: 1,
        ),
      );

      final restored = Order.fromJson(order.toJson());
      expect(restored.proof?.receivedBy, 'Pedro');
      expect(restored.proof?.photoPath, 'https://example.com/photo.jpg');
      expect(restored.status, OrderStatus.delivered);
    });

    test('all OrderStatus values serialize and deserialize', () {
      for (final status in OrderStatus.values) {
        final key = status.toJson();
        expect(OrderStatusX.fromJson(key), status);
      }
    });

    test('all PaymentMethod values serialize and deserialize', () {
      for (final method in PaymentMethod.values) {
        final key = method.toJson();
        expect(PaymentMethodX.fromJson(key), method);
      }
    });
  });

  group('UserProfile serialization', () {
    test('round-trip preserves all fields', () {
      final profile = UserProfile(
        uid: 'uid_123',
        name: 'Maria Santos',
        email: 'maria@example.com',
        phone: '0917 123 4567',
        address: 'Brgy. Mintal',
        role: UserRole.customer,
        createdAt: DateTime(2026, 1, 1),
        fcmToken: 'token_abc',
        lat: 7.0731,
        lng: 125.6128,
      );

      final json = profile.toJson();
      final restored = UserProfile.fromJson(json);

      expect(restored.uid, profile.uid);
      expect(restored.name, profile.name);
      expect(restored.email, profile.email);
      expect(restored.phone, profile.phone);
      expect(restored.address, profile.address);
      expect(restored.role, profile.role);
      expect(restored.createdAt, profile.createdAt);
      expect(restored.fcmToken, profile.fcmToken);
      expect(restored.lat, profile.lat);
      expect(restored.lng, profile.lng);
    });

    test('all UserRole values serialize and deserialize', () {
      for (final role in UserRole.values) {
        final key = role.toJson();
        expect(UserRoleX.fromJson(key), role);
      }
    });
  });
}
