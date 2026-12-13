import 'package:flutter_test/flutter_test.dart';
import 'package:aquago/models/station_settings.dart';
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

  group('delivery calendar', () {
    final now = DateTime(2026, 12, 12, 10, 30); // Saturday 10:30 AM

    test('windows cover the open hours in two-hour steps', () {
      final slots = deliverySlotsForDay(
        day: DateTime(2026, 12, 14),
        open: '07:00',
        close: '19:00',
        closed: false,
        now: now,
      );
      expect(slots.length, 6);
      expect(slots.first.start, DateTime(2026, 12, 14, 7));
      expect(slots.last.end, DateTime(2026, 12, 14, 19));
      expect(slots.every((slot) => slot.available), isTrue);
      expect(slots.first.label, '7:00 AM – 9:00 AM');
    });

    test('today: windows ending within the lead time are disabled', () {
      final slots = deliverySlotsForDay(
        day: now,
        open: '07:00',
        close: '19:00',
        closed: false,
        now: now,
      );
      // 7-9 ended; 9-11 ends 30 min from now (< 1 h lead); 11-1 is open.
      expect(slots.map((slot) => slot.available).toList(), [
        false,
        false,
        true,
        true,
        true,
        true,
      ]);
    });

    test('closed days have no windows and cannot be picked', () {
      expect(
        deliverySlotsForDay(
          day: DateTime(2026, 12, 13),
          open: '07:00',
          close: '19:00',
          closed: true,
          now: now,
        ),
        isEmpty,
      );
      expect(
        isDeliveryDayAvailable(
          day: DateTime(2026, 12, 13),
          open: '07:00',
          close: '19:00',
          closed: true,
          now: now,
        ),
        isFalse,
      );
    });

    test('today is unavailable after its last window', () {
      expect(
        isDeliveryDayAvailable(
          day: now,
          open: '07:00',
          close: '19:00',
          closed: false,
          now: DateTime(2026, 12, 12, 18, 30),
        ),
        isFalse,
      );
    });

    test('only the next 14 days, from today, can be picked', () {
      bool open(DateTime day) => isDeliveryDayAvailable(
        day: day,
        open: '07:00',
        close: '19:00',
        closed: false,
        now: now,
      );
      expect(open(DateTime(2026, 12, 11)), isFalse);
      expect(open(DateTime(2026, 12, 12)), isTrue);
      expect(open(DateTime(2026, 12, 25)), isTrue);
      expect(open(DateTime(2026, 12, 26)), isFalse);
    });
  });

  test('pickup fee defaults to 20 and round trips', () {
    expect(StationSettings.fromJson(const {}).pickupFee, kDefaultPickupFee);
    expect(kDefaultPickupFee, 20); // the Firestore rules use the same default
    final settings = StationSettings.safeDefaults().copyWith(pickupFee: 35);
    expect(StationSettings.fromJson(settings.toJson()).pickupFee, 35);
  });
}
