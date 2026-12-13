import 'package:aquago/models/order.dart';
import 'package:aquago/models/product.dart';
import 'package:aquago/models/settings_validators.dart';
import 'package:flutter_test/flutter_test.dart';

Order _order({PaymentMethod payment = PaymentMethod.gcash}) => Order(
  id: 'AG-0001',
  customerName: 'Test',
  phone: '09171234567',
  address: 'Somewhere',
  product: kProducts.first,
  payment: payment,
  schedule: 'Today',
  createdAt: DateTime(2026, 1, 1),
);

void main() {
  test('orders without a payment status read as unpaid', () {
    final order = Order.fromMap({..._order().toMap(), 'id': 'AG-0001'});
    expect(order.paymentStatus, PaymentStatus.unpaid);
    expect(order.needsGcashPayment, isTrue);
    expect(order.isGcashPaid, isFalse);
  });

  test('new orders never write a payment status', () {
    final map = _order().toMap();
    expect(map.containsKey('paymentStatus'), isFalse);
    expect(map.containsKey('gcashReference'), isFalse);
  });

  test('reads a verified GCash payment', () {
    final order = Order.fromMap({
      ..._order().toMap(),
      'id': 'AG-0001',
      'paymentStatus': 'verified',
      'gcashReference': '1234567890123',
    });
    expect(order.isGcashPaid, isTrue);
    expect(order.needsGcashPayment, isFalse);
    expect(order.gcashReference, '1234567890123');
    expect(order.paymentSummary, 'GCash · Paid');
  });

  test('cash orders never need a GCash payment', () {
    final order = _order(payment: PaymentMethod.cash);
    expect(order.needsGcashPayment, isFalse);
    expect(order.paymentSummary, 'Cash on delivery');
  });

  test('validates GCash reference numbers', () {
    expect(validateGcashReference('1234 567 890123'), isNull);
    expect(normalizeGcashReference('1234-567 890123'), '1234567890123');
    expect(validateGcashReference(''), isNotNull);
    expect(validateGcashReference('ABC123'), isNotNull);
    expect(validateGcashReference('1234'), isNotNull);
  });
}
