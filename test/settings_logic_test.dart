import 'package:flutter_test/flutter_test.dart';
import 'package:aquago/models/settings_validators.dart';
import 'package:aquago/models/order_lifecycle.dart';
import 'package:aquago/models/order.dart';
import 'package:aquago/models/product.dart';
import 'package:aquago/models/user_profile.dart';
import 'package:aquago/models/user_role.dart';

void main() {
  test('Philippine mobile validation', () {
    expect(isValidPhilippineMobile('0917 123 4567'), isTrue);
    expect(isValidPhilippineMobile('+63917-123-4567'), isTrue);
    expect(isValidPhilippineMobile('091712345'), isFalse);
  });

  test('rider setup validates email addresses', () {
    expect(isValidEmailAddress('rider@example.com'), isTrue);
    expect(isValidEmailAddress('RIDER@EXAMPLE.COM'), isTrue);
    expect(isValidEmailAddress('not-an-email'), isFalse);
  });

  test('price and fee ranges', () {
    expect(isValidPrice(1), isTrue);
    expect(isValidPrice(10000), isTrue);
    expect(isValidPrice(0), isFalse);
    expect(isValidDeliveryFee(1000), isTrue);
    expect(isValidDeliveryFee(1001), isFalse);
    expect(isValidFreeDeliveryGallons(0), isTrue);
    expect(isValidFreeDeliveryGallons(5), isTrue);
  });

  test('hours validation', () {
    expect(isValidHours('07:00', '19:00'), isTrue);
    expect(isValidHours('19:00', '07:00'), isFalse);
  });

  test('default address promotion and address limit', () {
    expect(isValidAddressLabel('Home'), isTrue);
    expect(isValidAddressLabel('Garage'), isFalse);
    expect(canAddAddress(4), isTrue);
    expect(canAddAddress(5), isFalse);
    expect(
      nextDefaultAddressId(
        remainingIds: const ['address-2'],
        deletingDefault: true,
      ),
      'address-2',
    );
  });

  test('free delivery calculation', () {
    expect(
      calculateDeliveryFee(
        quantity: 4,
        deliveryFee: 10,
        freeDeliveryMinGallons: 5,
      ),
      10,
    );
    expect(
      calculateDeliveryFee(
        quantity: 5,
        deliveryFee: 10,
        freeDeliveryMinGallons: 5,
      ),
      0,
    );
  });

  test('hours-based delivery slots', () {
    expect(
      generateDeliverySlots(
        day: DateTime(2026),
        open: '07:00',
        close: '19:00',
      ).isNotEmpty,
      isTrue,
    );
    expect(
      generateDeliverySlots(
        day: DateTime(2026),
        open: '07:00',
        close: '19:00',
        closed: true,
      ),
      isEmpty,
    );
  });

  test('order snapshot keeps unit price and delivery fee', () {
    final order = Order(
      id: 'snapshot',
      customerName: 'Customer',
      phone: '09170000000',
      address: 'Address',
      product: kProducts.first.copyWith(price: 30),
      quantity: 3,
      payment: PaymentMethod.cash,
      schedule: 'Today',
      createdAt: DateTime(2026),
      unitPrice: 30,
      deliveryFee: 10,
    );
    expect(order.subtotal, 90);
    expect(order.total, 100);
  });

  test(
    'rider assignment allows off-duty riders but requires active rider role',
    () {
      final owner = UserProfile(
        uid: 'owner',
        name: 'Owner',
        email: 'owner@example.com',
        phone: '',
        address: '',
        role: UserRole.owner,
        createdAt: DateTime(2026),
      );
      final rider = UserProfile(
        uid: 'rider',
        name: 'Rider',
        email: 'rider@example.com',
        phone: '',
        address: '',
        role: UserRole.rider,
        createdAt: DateTime(2026),
        active: true,
        onDuty: false,
      );
      final order = Order(
        id: 'test',
        customerName: 'Customer',
        phone: '09170000000',
        address: 'Address',
        product: kProducts.first,
        quantity: 2,
        payment: PaymentMethod.cash,
        schedule: 'Today',
        createdAt: DateTime(2026),
        status: OrderStatus.accepted,
      );
      expect(OrderLifecycle.canAssignRider(order, owner, rider: rider), isTrue);
      expect(
        OrderLifecycle.canAssignRider(
          order,
          owner,
          rider: rider.copyWith(role: UserRole.customer),
        ),
        isFalse,
      );
      expect(
        OrderLifecycle.canAssignRider(
          order,
          owner,
          rider: rider.copyWith(active: false),
        ),
        isFalse,
      );
      final activeDefaultRider = UserProfile.fromJson({
        'uid': 'rider-default-active',
        'name': 'Rider',
        'email': 'rider@example.com',
        'phone': '',
        'address': '',
        'role': 'rider',
        'createdAt': DateTime(2026).toIso8601String(),
      });
      expect(
        OrderLifecycle.canAssignRider(order, owner, rider: activeDefaultRider),
        isTrue,
      );
    },
  );
}
