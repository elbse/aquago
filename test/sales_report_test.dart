import 'package:aquago/models/order.dart';
import 'package:aquago/models/product.dart';
import 'package:aquago/models/sales_report.dart';
import 'package:flutter_test/flutter_test.dart';

// Wednesday, 16 December 2026, 3 PM.
final _now = DateTime(2026, 12, 16, 15);

var _next = 0;

/// An order of [quantity] refills at 25 each, no delivery fee.
Order _order({
  required OrderStatus status,
  DateTime? at,
  int quantity = 2,
  PaymentMethod payment = PaymentMethod.cash,
}) {
  final when = at ?? _now;
  final order = Order(
    id: 'AG-${_next++}',
    customerName: 'Test',
    phone: '09171234567',
    address: 'Somewhere',
    product: kProducts.first,
    quantity: quantity,
    unitPrice: 25,
    deliveryFee: 0,
    payment: payment,
    schedule: 'Today',
    createdAt: when,
    status: status,
    proof: status == OrderStatus.delivered
        ? DeliveryProof(
            photoPath: null,
            receivedBy: 'Test',
            deliveredAt: when,
            cashCollected: payment == PaymentMethod.cash,
            gallonsReturned: 0,
          )
        : null,
  );
  if (status == OrderStatus.cancelled) {
    order.timeline[OrderStatus.cancelled] = when;
  }
  return order;
}

void main() {
  test('counts only delivered orders in the period as sales', () {
    final orders = [
      _order(status: OrderStatus.delivered), // 50, cash
      _order(
        status: OrderStatus.delivered,
        quantity: 4,
        payment: PaymentMethod.gcash,
      ), // 100, gcash
      _order(status: OrderStatus.pending), // not a sale
      _order(status: OrderStatus.cancelled),
      _order(
        status: OrderStatus.delivered,
        at: _now.subtract(const Duration(days: 1)),
      ), // yesterday
    ];
    final r = SalesReport.fromOrders(orders, ReportPeriod.daily, _now);

    expect(r.sales, 150);
    expect(r.cash, 50);
    expect(r.gcash, 100);
    expect(r.gallons, 6);
    expect(r.completed, 2);
    expect(r.cancelled, 1);
    expect(r.previousSales, 50);
    expect(r.changePercent, 200);
    expect(r.averageOrder, 75);
    expect(r.cashPercent, 33);
  });

  test('daily bars group sales into two-hour slots', () {
    final r = SalesReport.fromOrders(
      [_order(status: OrderStatus.delivered)], // 3 PM
      ReportPeriod.daily,
      _now,
    );
    expect(r.labels, ['6AM', '8AM', '10AM', '12PM', '2PM', '4PM', '6PM']);
    expect(r.values, [0, 0, 0, 0, 50, 0, 0]);
    expect(r.fullLabels[r.peakIndex], '2 PM');
  });

  test('weekly report starts on Monday and compares with last week', () {
    final orders = [
      _order(status: OrderStatus.delivered, at: DateTime(2026, 12, 14, 9)),
      _order(status: OrderStatus.delivered, at: DateTime(2026, 12, 13, 9)),
    ];
    final r = SalesReport.fromOrders(orders, ReportPeriod.weekly, _now);

    expect(r.sales, 50); // Monday 14th only
    expect(r.values.first, 50);
    expect(r.previousSales, 50); // Sunday 13th was last week
    expect(r.changePercent, 0);
  });

  test('monthly report has a fifth bar for days 29 to 31', () {
    final r = SalesReport.fromOrders(
      [_order(status: OrderStatus.delivered, at: DateTime(2026, 12, 30, 9))],
      ReportPeriod.monthly,
      _now,
    );
    expect(r.labels, ['Wk 1', 'Wk 2', 'Wk 3', 'Wk 4', 'Wk 5']);
    expect(r.values.last, 50);
  });

  test('an empty period has no sales and no change percentage', () {
    final r = SalesReport.fromOrders(const [], ReportPeriod.monthly, _now);
    expect(r.hasSales, isFalse);
    expect(r.changePercent, isNull);
    expect(r.averageOrder, 0);
    expect(r.completionRate, 0);
  });
}
