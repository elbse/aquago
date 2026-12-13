import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/customer.dart';
import '../models/container_adjustment.dart';
import '../models/container_ledger.dart';
import '../models/order.dart';
import '../models/order_lifecycle.dart';
import '../models/settings_validators.dart';
import '../models/user_profile.dart';
import '../models/user_role.dart';
import '../services/order_repository.dart';
import '../services/station_settings_service.dart';

class AppStore extends ChangeNotifier {
  AppStore({OrderRepository? repository})
    : _repository = repository ?? OrderRepository.instance;

  static final AppStore instance = AppStore();

  final OrderRepository _repository;
  OrderRepository get repository => _repository;
  final Map<String, Order> _ordersById = {};
  final List<Customer> customers = [];
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  UserProfile? currentUserProfile;
  int _sessionGeneration = 0;

  bool ordersReady = false;
  String? ordersError;
  bool customersReady = false;
  String? customersError;
  bool statsReady = false;
  String? statsError;

  // Station container totals (owner). Everything else is derived.
  int totalContainers = 0;
  int withCustomers = 0;
  int soldTotal = 0;
  int lostTotal = 0;

  /// True once the owner has recorded the one-time opening balance.
  bool openingRecorded = false;

  /// Newest owner adjustments (owner only).
  List<ContainerAdjustment> containerAdjustments = const [];

  /// Station containers the signed-in customer holds (customer only).
  int myHeldContainers = 0;
  bool myHeldContainersReady = false;

  int get availableContainers => totalContainers - withCustomers;

  /// Empties that came back today: borrow deliveries plus return adjustments.
  int get containersReturnedToday {
    final fromDeliveries = orders
        .where(
          (order) =>
              order.status == OrderStatus.delivered &&
              order.containerOption == ContainerOption.borrow &&
              _isToday(order.proof?.deliveredAt ?? order.createdAt),
        )
        .fold<int>(0, (sum, order) => sum + (order.emptiesCollected ?? 0));
    final fromAdjustments = containerAdjustments
        .where(
          (adjustment) =>
              adjustment.type == ContainerAdjustmentType.customerReturn &&
              adjustment.createdAt != null &&
              _isToday(adjustment.createdAt!),
        )
        .fold<int>(0, (sum, adjustment) => sum + adjustment.quantity);
    return fromDeliveries + fromAdjustments;
  }

  /// Containers sold by deliveries completed on or after [since].
  int containersSoldSince(DateTime since) => orders
      .where(
        (order) =>
            order.status == OrderStatus.delivered &&
            !(order.proof?.deliveredAt ?? order.createdAt).isBefore(since),
      )
      .fold<int>(0, (sum, order) => sum + (order.soldDelta ?? 0));

  /// Customers holding station containers, overdue ones first, then by
  /// how many they hold.
  List<Customer> containerHolders({
    required int overdueDays,
    required DateTime now,
  }) {
    bool overdue(Customer c) => isContainerOverdue(
      heldContainers: c.heldContainers,
      lastContainerAt: c.lastContainerAt,
      now: now,
      overdueDays: overdueDays,
    );
    return customers.where((c) => c.heldContainers > 0).toList()
      ..sort((a, b) {
        final aOver = overdue(a);
        final bOver = overdue(b);
        if (aOver != bOver) return aOver ? -1 : 1;
        return b.heldContainers.compareTo(a.heldContainers);
      });
  }
  List<Order> get orders {
    final result = _ordersById.values.toList();
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  int get salesToday => orders
      .where(
        (order) =>
            order.status == OrderStatus.delivered &&
            _isToday(order.proof?.deliveredAt ?? order.createdAt),
      )
      .fold<int>(0, (total, order) => total + order.total);

  int get ordersToday =>
      orders.where((order) => _isToday(order.createdAt)).length;

  int get deliveredToday => orders
      .where(
        (order) =>
            order.status == OrderStatus.delivered &&
            _isToday(order.proof?.deliveredAt ?? order.createdAt),
      )
      .length;

  int get pendingCount =>
      orders.where((order) => order.status == OrderStatus.pending).length;

  List<Order> get myOrders {
    final uid = currentUserProfile?.uid;
    final result = orders
        .where((order) => uid != null && order.customerId == uid)
        .toList();
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  Order? get currentOrder {
    final list = myOrders;
    for (final order in list) {
      if (order.isActive) return order;
    }
    return list.isEmpty ? null : list.first;
  }

  List<Order> get activeOrders =>
      orders.where((order) => order.isActive).toList();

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
    final result = orders
        .where(
          (order) =>
              order.riderId == uid && order.status == OrderStatus.delivered,
        )
        .toList();
    result.sort(
      (a, b) => (b.proof?.deliveredAt ?? b.createdAt).compareTo(
        a.proof?.deliveredAt ?? a.createdAt,
      ),
    );
    return result;
  }

  int get riderCompleted => riderHistory
      .where((order) => _isToday(order.proof?.deliveredAt ?? order.createdAt))
      .length;

  int get riderCashToCollect => riderOrders
      .where((order) => order.payment == PaymentMethod.cash)
      .fold<int>(0, (total, order) => total + order.total);

  Future<void> start(UserProfile user, {bool force = false}) async {
    final current = currentUserProfile;
    if (!force &&
        current?.uid == user.uid &&
        current?.role == user.role &&
        _subscriptions.isNotEmpty) {
      currentUserProfile = user;
      notifyListeners();
      return;
    }

    final generation = ++_sessionGeneration;
    final oldSubscriptions = List<StreamSubscription<dynamic>>.from(
      _subscriptions,
    );
    _subscriptions.clear();
    _clearSessionData();
    _repository.clearPhotoCache();
    currentUserProfile = user;
    notifyListeners();

    await Future.wait(
      oldSubscriptions.map((subscription) => subscription.cancel()),
    );
    if (generation != _sessionGeneration) return;

    _subscriptions.add(
      _repository
          .watchOrders(user)
          .listen(
            (incoming) {
              if (generation != _sessionGeneration) return;
              _mergeOrders(incoming);
              ordersReady = true;
              ordersError = null;
              notifyListeners();
            },
            onError: (Object error) {
              if (generation != _sessionGeneration) return;
              ordersError = _messageFor(error);
              notifyListeners();
            },
          ),
    );

    if (user.role == UserRole.owner) {
      _subscriptions.add(
        _repository.watchCustomers().listen(
          (incoming) {
            if (generation != _sessionGeneration) return;
            _mergeCustomers(incoming);
            customersReady = true;
            customersError = null;
            notifyListeners();
          },
          onError: (Object error) {
            if (generation != _sessionGeneration) return;
            customersError = _messageFor(error);
            notifyListeners();
          },
        ),
      );
      _subscriptions.add(
        _repository.watchStationStats().listen(
          (stats) {
            if (generation != _sessionGeneration) return;
            totalContainers = _intValue(stats?['totalContainers']);
            withCustomers = _intValue(stats?['withCustomers']);
            soldTotal = _intValue(stats?['soldTotal']);
            lostTotal = _intValue(stats?['lostTotal']);
            openingRecorded = stats?['openingAdjustmentId'] != null;
            statsReady = true;
            statsError = null;
            notifyListeners();
          },
          onError: (Object error) {
            if (generation != _sessionGeneration) return;
            statsError = _messageFor(error);
            notifyListeners();
          },
        ),
      );
      _subscriptions.add(
        _repository.watchAdjustments().listen(
          (incoming) {
            if (generation != _sessionGeneration) return;
            containerAdjustments = incoming;
            notifyListeners();
          },
          onError: (Object error) {
            // The movement history shows what it has; totals are unaffected.
          },
        ),
      );
    }

    if (user.role == UserRole.customer) {
      try {
        _subscriptions.add(
          _repository.watchHeldContainers(user.uid).listen(
            (held) {
              if (generation != _sessionGeneration) return;
              myHeldContainers = held;
              myHeldContainersReady = true;
              notifyListeners();
            },
            onError: (Object error) {
              if (generation != _sessionGeneration) return;
              myHeldContainersReady = true;
              notifyListeners();
            },
          ),
        );
      } catch (_) {
        // No Firestore (widget tests): the customer simply holds nothing.
        myHeldContainersReady = true;
      }
    }
  }

  Future<void> stop() async {
    ++_sessionGeneration;
    final oldSubscriptions = List<StreamSubscription<dynamic>>.from(
      _subscriptions,
    );
    _subscriptions.clear();
    _clearSessionData();
    _repository.clearPhotoCache();
    currentUserProfile = null;
    notifyListeners();
    await Future.wait(
      oldSubscriptions.map((subscription) => subscription.cancel()),
    );
  }

  void setCurrentUserProfile(UserProfile? profile) {
    if (profile == null) {
      unawaited(stop());
      return;
    }
    if (currentUserProfile?.uid == profile.uid &&
        currentUserProfile?.role == profile.role) {
      currentUserProfile = profile;
      notifyListeners();
      return;
    }
    unawaited(start(profile));
  }

  Future<void> retryOrders() async {
    final user = currentUserProfile;
    if (user != null) await start(user, force: true);
  }

  /// Places one order with one line per product. Prices and container
  /// settings are taken from the station settings at this moment.
  Future<Order> placeOrder({
    required List<OrderItem> items,
    required String address,
    required String schedule,
    required PaymentMethod payment,
    DateTime? scheduledStart,
    double? deliveryLat,
    double? deliveryLng,
    ContainerOption? containerOption,
  }) async {
    final user = _requireUser();
    final settings = StationSettingsService.instance.settings;
    final lines = <OrderItem>[];
    for (final item in items.where((item) => item.quantity > 0)) {
      final index = item.productIndex;
      final stationProduct = index >= 0 && index < settings.products.length
          ? settings.products[index]
          : null;
      if (stationProduct != null && !stationProduct.isOffered) {
        throw LifecycleException('${item.product.name} is unavailable.');
      }
      lines.add(
        OrderItem(
          product: stationProduct == null
              ? item.product
              : item.product.copyWith(price: stationProduct.price),
          quantity: item.quantity,
          unitPrice: stationProduct?.price ?? item.product.price,
          containerMode:
              stationProduct?.containerMode ??
              OrderItem.defaultContainerModeFor(item.product),
        ),
      );
    }
    if (lines.isEmpty) {
      throw const LifecycleException('Add at least one product.');
    }
    final draft = Order(
      id: '',
      customerName: user.name,
      phone: user.phone,
      address: address,
      items: lines,
      payment: payment,
      schedule: schedule,
      createdAt: DateTime.now(),
    );
    final order = await _repository.createOrder(
      user: user,
      items: lines,
      address: address,
      schedule: schedule,
      payment: payment,
      deliveryFee: calculateDeliveryFee(
        quantity: draft.quantity,
        deliveryFee: settings.deliveryFee,
        freeDeliveryMinGallons: settings.freeDeliveryMinGallons,
      ),
      containerOption: resolveOrderContainerOption(
        refillQuantity: draft.refillQuantity,
        requested: containerOption,
        heldContainers: myHeldContainers,
      ),
      scheduledStart: scheduledStart,
      deliveryLat: deliveryLat,
      deliveryLng: deliveryLng,
    );
    return _rememberPlacedOrder(order);
  }

  /// Keeps a just-created order unless the stream already delivered it.
  Order _rememberPlacedOrder(Order order) {
    final streamedOrder = _ordersById[order.id];
    if (streamedOrder == null) {
      _ordersById[order.id] = order;
    }
    notifyListeners();
    return streamedOrder ?? order;
  }

  Future<void> setStatus(Order order, OrderStatus status) async {
    await _repository.changeStatus(
      user: _requireUser(),
      order: order,
      to: status,
    );
    order.status = status;
    order.timeline[status] = DateTime.now();
    notifyListeners();
  }

  Future<void> cancelOrder(Order order) =>
      setStatus(order, OrderStatus.cancelled);

  /// Customer sends the GCash reference number for [order].
  Future<void> submitGcashPayment(Order order, String reference) async {
    await _repository.submitGcashPayment(
      user: _requireUser(),
      order: order,
      reference: reference,
    );
    order.paymentStatus = PaymentStatus.submitted;
    order.gcashReference = normalizeGcashReference(reference);
    notifyListeners();
  }

  /// Owner confirms ([approve]) or rejects a sent GCash payment.
  Future<void> reviewGcashPayment(Order order, {required bool approve}) async {
    await _repository.reviewGcashPayment(
      user: _requireUser(),
      order: order,
      approve: approve,
    );
    order.paymentStatus =
        approve ? PaymentStatus.verified : PaymentStatus.rejected;
    notifyListeners();
  }

  Future<void> assignRider(Order order, String riderUid) async {
    final rider = await _repository.assignRider(
      user: _requireUser(),
      order: order,
      riderUid: riderUid,
    );
    order.riderId = rider.uid;
    order.rider = rider.name;
    notifyListeners();
  }

  Future<void> deliver(
    Order order,
    DeliveryProof proof, {
    required Uint8List? photoBytes,
    ContainerOption? fallbackOption,
  }) async {
    await _repository.deliver(
      user: _requireUser(),
      order: order,
      proof: proof,
      photoBytes: photoBytes,
      fallbackOption: fallbackOption,
    );
    final delivered = proof.containersDelivered ?? order.quantity;
    final empties = proof.emptiesCollected ?? proof.gallonsReturned;
    order.containerOption ??= fallbackOption;
    order.status = OrderStatus.delivered;
    order.proof = DeliveryProof(
      photoPath: null,
      hasPhoto: photoBytes != null,
      receivedBy: proof.receivedBy.trim(),
      deliveredAt: proof.deliveredAt,
      cashCollected: proof.cashCollected,
      gallonsReturned: empties,
      note: proof.note.trim(),
      containersDelivered: delivered,
      emptiesCollected: empties,
    );
    order.timeline[OrderStatus.delivered] = DateTime.now();
    notifyListeners();
  }

  Future<Map<String, String>> startTrip(List<Order> orders) async {
    final skipped = await _repository.startTrip(
      user: _requireUser(),
      orders: orders,
    );
    final startedAt = DateTime.now();
    for (final order in orders) {
      if (!skipped.containsKey(order.id)) {
        order.status = OrderStatus.outForDelivery;
        order.timeline[OrderStatus.outForDelivery] = startedAt;
      }
    }
    notifyListeners();
    return skipped;
  }

  /// Asks a rider to collect empty station containers, for the station's
  /// pickup fee.
  Future<Order> requestEmptyPickup({
    required int quantity,
    required String address,
    required String schedule,
    required PaymentMethod payment,
    DateTime? scheduledStart,
    double? deliveryLat,
    double? deliveryLng,
  }) async {
    final order = await _repository.createPickupRequest(
      user: _requireUser(),
      quantity: quantity,
      address: address,
      schedule: schedule,
      payment: payment,
      fee: StationSettingsService.instance.settings.pickupFee,
      scheduledStart: scheduledStart,
      deliveryLat: deliveryLat,
      deliveryLng: deliveryLng,
    );
    return _rememberPlacedOrder(order);
  }

  Future<void> recordOpeningBalance({
    required int totalContainers,
    required String reason,
    Map<String, int> customerHeld = const {},
  }) => _repository.recordOpeningBalance(
    user: _requireUser(),
    totalContainers: totalContainers,
    reason: reason,
    customerHeld: customerHeld,
  );

  Future<void> recordContainerAdjustment({
    required ContainerAdjustmentType type,
    required int quantity,
    required String reason,
    String? customerId,
    bool increase = true,
  }) => _repository.recordContainerAdjustment(
    user: _requireUser(),
    type: type,
    quantity: quantity,
    reason: reason,
    customerId: customerId,
    increase: increase,
  );

  UserProfile _requireUser() {
    final user = currentUserProfile;
    if (user == null) {
      throw const LifecycleException('Sign in before updating this order.');
    }
    return user;
  }

  void _mergeOrders(List<Order> incoming) {
    final nextIds = <String>{};
    for (final order in incoming) {
      nextIds.add(order.id);
      final existing = _ordersById[order.id];
      if (existing == null) {
        _ordersById[order.id] = order;
      } else {
        existing.updateFrom(order);
      }
    }
    _ordersById.removeWhere((id, _) => !nextIds.contains(id));
  }

  void _mergeCustomers(List<Customer> incoming) {
    final existingById = {
      for (final customer in customers) customer.id: customer,
    };
    final next = <Customer>[];
    for (final customer in incoming) {
      final existing = existingById[customer.id];
      if (existing == null) {
        next.add(customer);
      } else {
        existing.updateFrom(customer);
        next.add(existing);
      }
    }
    customers
      ..clear()
      ..addAll(next);
  }

  void _clearSessionData() {
    _ordersById.clear();
    customers.clear();
    ordersReady = false;
    ordersError = null;
    customersReady = false;
    customersError = null;
    statsReady = false;
    statsError = null;
    totalContainers = 0;
    withCustomers = 0;
    soldTotal = 0;
    lostTotal = 0;
    openingRecorded = false;
    containerAdjustments = const [];
    myHeldContainers = 0;
    myHeldContainersReady = false;
  }

  String _messageFor(Object error) => _repository.errorMessage(error);

  static int _intValue(Object? value) => (value as num?)?.toInt() ?? 0;

  static bool _isToday(DateTime value) {
    final now = DateTime.now();
    final local = value.toLocal();
    return local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
  }
}
