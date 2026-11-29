import 'package:flutter/foundation.dart';

import '../models/customer.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/order_lifecycle.dart';
import '../models/user_role.dart';
import '../models/user_profile.dart';
import '../services/user_service.dart';
import '../services/station_settings_service.dart';
import '../models/settings_validators.dart';

/// One shared, in-memory store so all three roles see the same data.
/// Example: the customer places an order, the owner accepts it, the rider
/// delivers it with proof, and the customer sees the photo.
/// Replace this with a real backend later; the screens only call these methods.
class AppStore extends ChangeNotifier {
  AppStore._() {
    _seed();
  }

  static final AppStore instance = AppStore._();

  // Sample numbers for "today" that live orders add to.
  static const int baseSalesToday = 8450;
  static const int baseOrdersToday = 47;
  static const int baseDeliveredToday = 38;
  static const int baseRiderCompleted = 8;

  final List<Order> orders = [];
  final List<Customer> customers = [];
  UserProfile? currentUserProfile;

  int _nextNumber = 14;
  int sessionSales = 0;
  int sessionOrders = 0;
  int sessionDelivered = 0;
  int sessionRiderDelivered = 0;

  int totalContainers = 200;
  int withCustomers = 128;
  int returnedToday = 14;
  int notReturned = 21;

  int get availableContainers => totalContainers - withCustomers;
  int get salesToday => baseSalesToday + sessionSales;
  int get ordersToday => baseOrdersToday + sessionOrders;
  int get deliveredToday => baseDeliveredToday + sessionDelivered;
  int get pendingCount =>
      orders.where((o) => o.status == OrderStatus.pending).length;

  List<Order> get myOrders {
    final user = currentUserProfile;
    final list = orders
        .where((order) => user != null && order.customerId == user.uid)
        .toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Order? get currentOrder {
    final list = myOrders;
    for (final order in list) {
      if (order.isActive) return order;
    }
    return list.isEmpty ? null : list.first;
  }

  List<Order> get activeOrders => orders.where((o) => o.isActive).toList();

  void setCurrentUserProfile(UserProfile? profile) {
    currentUserProfile = profile;
    notifyListeners();
  }

  List<Order> get riderOrders {
    final uid = currentUserProfile?.uid;
    if (uid == null || uid.isEmpty) return [];
    return orders
        .where((order) => order.riderId == uid && order.isActive)
        .toList();
  }

  List<Order> get riderHistory {
    final uid = currentUserProfile?.uid;
    if (uid == null || uid.isEmpty) return [];
    final list = orders
        .where(
          (order) =>
              order.riderId == uid && order.status == OrderStatus.delivered,
        )
        .toList();
    list.sort(
      (a, b) => (b.proof?.deliveredAt ?? b.createdAt).compareTo(
        a.proof?.deliveredAt ?? a.createdAt,
      ),
    );
    return list;
  }

  int get riderCompleted => baseRiderCompleted + sessionRiderDelivered;

  int get riderCashToCollect => riderOrders
      .where((o) => o.payment == PaymentMethod.cash)
      .fold<int>(0, (sum, o) => sum + o.total);

  Order placeOrder({
    required Product product,
    required int quantity,
    required String address,
    required String schedule,
    required PaymentMethod payment,
    DateTime? scheduledStart,
  }) {
    final settings = StationSettingsService.instance.settings;
    final index = kProducts.indexWhere((item) => item.id == product.id);
    final stationProduct = index >= 0 && index < settings.products.length
        ? settings.products[index]
        : null;
    if (stationProduct != null && !stationProduct.available) {
      throw const LifecycleException('This product is unavailable.');
    }
    final snappedProduct = stationProduct == null
        ? product
        : product.copyWith(price: stationProduct.price);
    final snappedFee = calculateDeliveryFee(
      quantity: quantity,
      deliveryFee: settings.deliveryFee,
      freeDeliveryMinGallons: settings.freeDeliveryMinGallons,
    );
    final order = Order(
      id: 'AG-${_nextNumber.toString().padLeft(4, '0')}',
      customerName: currentUserProfile?.displayName ?? 'there',
      phone: currentUserProfile?.phone ?? '',
      address: address,
      product: snappedProduct,
      quantity: quantity,
      payment: payment,
      schedule: schedule,
      createdAt: DateTime.now(),
      scheduledStart: scheduledStart,
      customerId: currentUserProfile?.uid,
      unitPrice: snappedProduct.price,
      deliveryFee: snappedFee,
    )..seedTimeline();
    _nextNumber++;
    sessionOrders++;
    orders.insert(0, order);
    notifyListeners();
    return order;
  }

  void setStatus(Order order, OrderStatus status) {
    _changeStatus(order, status);
  }

  void cancelOrder(Order order) {
    _changeStatus(order, OrderStatus.cancelled);
  }

  Future<void> assignRider(Order order, String riderUid) async {
    _checkLifecycle(order: order, assigningRider: true);
    final rider = await UserService.instance.getUserProfile(riderUid);
    if (rider == null ||
        rider.uid.isEmpty ||
        rider.role != UserRole.rider ||
        !rider.active) {
      throw const LifecycleException('Choose an active rider account.');
    }
    order.rider = rider.name;
    order.riderId = rider.uid;
    notifyListeners();
  }

  /// Called when the rider confirms delivery with proof.
  void deliver(Order order, DeliveryProof proof) {
    _checkLifecycle(order: order, to: OrderStatus.delivered, proof: proof);
    order.proof = proof;
    sessionSales += order.total;
    sessionDelivered++;
    sessionRiderDelivered++;
    if (proof.gallonsReturned > 0) {
      withCustomers = (withCustomers - proof.gallonsReturned)
          .clamp(0, totalContainers)
          .toInt();
      returnedToday += proof.gallonsReturned;
    }
    for (final customer in customers) {
      if (customer.name == order.customerName) {
        customer.orders++;
        customer.gallons = (customer.gallons - proof.gallonsReturned)
            .clamp(0, 999)
            .toInt();
      }
    }
    order.status = OrderStatus.delivered;
    order.timeline[OrderStatus.delivered] = DateTime.now();
    notifyListeners();
  }

  void _changeStatus(Order order, OrderStatus status, {DeliveryProof? proof}) {
    _checkLifecycle(order: order, to: status, proof: proof);
    order.status = status;
    order.timeline[status] = DateTime.now();
    notifyListeners();
  }

  void _checkLifecycle({
    required Order order,
    OrderStatus? to,
    DeliveryProof? proof,
    bool assigningRider = false,
  }) {
    final user = currentUserProfile;
    if (user == null) {
      throw const LifecycleException('Sign in before updating this order.');
    }

    if (assigningRider) {
      if (user.role != UserRole.owner) {
        throw const LifecycleException('Only the owner can assign a rider.');
      }
      if (!OrderLifecycle.canAssignRider(order, user)) {
        throw const LifecycleException(
          'Riders can only be assigned while an order is accepted or preparing.',
        );
      }
      return;
    }

    if (to == null) {
      throw const LifecycleException('A target order status is required.');
    }
    final reason = OrderLifecycle.blockReason(
      order: order,
      to: to,
      user: user,
      proof: proof,
    );
    if (reason != null) throw LifecycleException(reason);
  }

  /// Staff record one gallon handed out or brought back.
  void recordGallons(Customer customer, {int delivered = 0, int returned = 0}) {
    customer.gallons = (customer.gallons + delivered - returned)
        .clamp(0, 999)
        .toInt();
    withCustomers = (withCustomers + delivered - returned)
        .clamp(0, totalContainers)
        .toInt();
    returnedToday += returned;
    notifyListeners();
  }

  void _seed() {
    final now = DateTime.now();
    final refill = kProducts[0];
    final bundle = kProducts[2];

    Order make(
      String id,
      String name,
      String phone,
      String address,
      Product product,
      int quantity,
      PaymentMethod payment,
      String schedule,
      OrderStatus status,
      Duration ago, {
      String? rider,
      String notes = '',
    }) {
      final created = now.subtract(ago);
      final order = Order(
        id: id,
        customerName: name,
        phone: phone,
        address: address,
        product: product,
        quantity: quantity,
        payment: payment,
        schedule: schedule,
        createdAt: created,
        status: status,
        rider: rider,
        notes: notes,
      )..seedTimeline();
      if (status == OrderStatus.delivered) {
        order.proof = DeliveryProof(
          photoPath: null,
          receivedBy: name,
          deliveredAt: created.add(const Duration(minutes: 36)),
          cashCollected: payment == PaymentMethod.cash,
          gallonsReturned: 1,
        );
      }
      return order;
    }

    const cash = PaymentMethod.cash;
    const gcash = PaymentMethod.gcash;
    const maria = 'Maria Santos';

    orders.addAll([
      make(
        'AG-0013',
        'Pedro Reyes',
        '0928 555 0182',
        'Purok 4, Brgy. Talomo',
        refill,
        3,
        cash,
        'Today, 3:00–5:00 PM',
        OrderStatus.pending,
        const Duration(minutes: 5),
      ),
      make(
        'AG-0012',
        maria,
        '0917 123 4567',
        'Blk 5 Lot 3, Brgy. Mintal',
        refill,
        2,
        cash,
        'Today, 2:00–4:00 PM',
        OrderStatus.preparing,
        const Duration(minutes: 40),
        notes: 'Leave at the gate. Collect empty gallons.',
      ),
      make(
        'AG-0011',
        'Ana Cruz',
        '0905 311 7744',
        'Dormitory, Brgy. Matina',
        refill,
        5,
        gcash,
        'Today, 3:00–5:00 PM',
        OrderStatus.preparing,
        const Duration(minutes: 25),
        notes: 'Call on arrival.',
      ),
      make(
        'AG-0009',
        maria,
        '0917 123 4567',
        'Blk 5 Lot 3, Brgy. Mintal',
        refill,
        3,
        cash,
        'Delivered',
        OrderStatus.delivered,
        const Duration(days: 3),
      ),
      make(
        'AG-0008',
        'Jun Santos',
        '0933 220 1187',
        'Purok 2, Brgy. Bangkal',
        refill,
        2,
        cash,
        'Delivered',
        OrderStatus.delivered,
        const Duration(days: 1),
      ),
      make(
        'AG-0006',
        maria,
        '0917 123 4567',
        'Blk 5 Lot 3, Brgy. Mintal',
        bundle,
        1,
        gcash,
        'Delivered',
        OrderStatus.delivered,
        const Duration(days: 10),
      ),
      make(
        'AG-0005',
        'Lito Mercado',
        '0912 774 3300',
        'Brgy. Toril',
        refill,
        3,
        cash,
        'Delivered',
        OrderStatus.delivered,
        const Duration(days: 2),
      ),
      make(
        'AG-0003',
        maria,
        '0917 123 4567',
        'Blk 5 Lot 3, Brgy. Mintal',
        refill,
        2,
        cash,
        'Cancelled',
        OrderStatus.cancelled,
        const Duration(days: 17),
      ),
    ]);

    customers.addAll([
      Customer(
        name: maria,
        phone: '0917 123 4567',
        address: 'Blk 5 Lot 3, Brgy. Mintal',
        orders: 12,
        balance: 0,
        gallons: 2,
      ),
      Customer(
        name: 'Pedro Reyes',
        phone: '0928 555 0182',
        address: 'Purok 4, Brgy. Talomo',
        orders: 31,
        balance: 120,
        gallons: 4,
      ),
      Customer(
        name: 'Ana Cruz',
        phone: '0905 311 7744',
        address: 'Dormitory, Brgy. Matina',
        orders: 58,
        balance: 0,
        gallons: 9,
      ),
      Customer(
        name: 'Lito Mercado',
        phone: '0912 774 3300',
        address: 'Brgy. Toril',
        orders: 7,
        balance: 0,
        gallons: 3,
      ),
      Customer(
        name: 'Jun Santos',
        phone: '0933 220 1187',
        address: 'Purok 2, Brgy. Bangkal',
        orders: 19,
        balance: 45,
        gallons: 2,
      ),
    ]);
  }
}
