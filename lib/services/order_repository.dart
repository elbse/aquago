import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart' hide Order;

import '../models/container_adjustment.dart';
import '../models/container_ledger.dart';
import '../models/customer.dart';
import '../models/order.dart';
import '../models/order_lifecycle.dart';
import '../models/product.dart';
import '../models/settings_validators.dart';
import '../models/user_profile.dart';
import '../models/user_role.dart';

class OrderRepositoryException implements Exception {
  const OrderRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

class OrderRepository {
  OrderRepository();

  static final OrderRepository instance = OrderRepository();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  final Map<String, Future<Uint8List?>> _photoCache = {};

  void clearPhotoCache() => _photoCache.clear();

  String errorMessage(Object error) => error is FirebaseException
      ? _friendlyMessage(error)
      : error is OrderRepositoryException
      ? error.message
      : 'Could not sync orders. Try again.';

  Stream<List<Order>> watchOrders(UserProfile user) {
    Query<Map<String, dynamic>> query = _db.collection('orders');
    switch (user.role) {
      case UserRole.customer:
        query = query.where('customerUid', isEqualTo: user.uid);
        break;
      case UserRole.rider:
        query = query.where('riderUid', isEqualTo: user.uid);
        break;
      case UserRole.owner:
        query = query.orderBy('createdAt', descending: true).limit(300);
        break;
    }

    return query.snapshots().map((snapshot) {
      final orders = snapshot.docs
          .map(
            (document) => Order.fromMap({
              ..._normalizeMap(document.data()),
              'id': document.id,
            }),
          )
          .toList();
      orders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return orders;
    });
  }

  Stream<List<Customer>> watchCustomers() => _db
      .collection('customers')
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map(
              (document) => Customer.fromMap(
                document.id,
                _normalizeMap(document.data()),
              ),
            )
            .toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
      );

  Stream<Map<String, dynamic>?> watchStationStats() => _db
      .collection('stats')
      .doc('station')
      .snapshots()
      .map((snapshot) {
        final data = snapshot.data();
        return data == null ? null : _normalizeMap(data);
      });

  Stream<Map<String, dynamic>?> watchLiveLocation(String orderId) =>
      _db.collection('liveLocations').doc(orderId).snapshots().map((snapshot) {
        final data = snapshot.data();
        return data == null ? null : _normalizeMap(data);
      });

  Stream<List<Map<String, dynamic>>> watchLiveLocations() =>
      _db.collection('liveLocations').snapshots().map(
            (snapshot) => snapshot.docs
                .map((document) => _normalizeMap({
                      ...document.data(),
                      'orderId': document.id,
                    }))
                .toList(growable: false),
          );

  Future<void> updateLiveLocation({
    required String orderId,
    required String riderUid,
    required double latitude,
    required double longitude,
    double? accuracy,
  }) async {
    await _db.collection('liveLocations').doc(orderId).set({
      'riderUid': riderUid,
      'location': GeoPoint(latitude, longitude),
      'updatedAt': FieldValue.serverTimestamp(),
      ...accuracy == null ? const <String, dynamic>{} : {'accuracy': accuracy},
    }, SetOptions(merge: true));
  }

  Future<void> deleteLiveLocation(String orderId) async {
    await _db.collection('liveLocations').doc(orderId).delete();
  }

  Future<Order> createOrder({
    required UserProfile user,
    required List<OrderItem> items,
    required String address,
    required String schedule,
    required PaymentMethod payment,
    required int deliveryFee,
    required ContainerOption containerOption,
    DateTime? scheduledStart,
    double? deliveryLat,
    double? deliveryLng,
  }) => _withFriendlyErrors(() async {
    _requireRole(user, UserRole.customer);
    if (address.trim().isEmpty) {
      throw const LifecycleException('Enter a delivery address.');
    }
    if (items.isEmpty || items.any((item) => item.quantity < 1)) {
      throw const LifecycleException('Add at least one product.');
    }
    if (items.length > kMaxOrderLines) {
      throw const LifecycleException(
        'An order can have up to $kMaxOrderLines different products.',
      );
    }
    if (items.any((item) => item.productIndex < 0)) {
      throw const LifecycleException('A product in this order is not sold.');
    }
    if (items.map((item) => item.productIndex).toSet().length != items.length) {
      throw const LifecycleException('Each product can be added once.');
    }

    return _insertOrder(
      (id, now) => Order(
        id: id,
        customerId: user.uid,
        customerName: user.name,
        phone: user.phone,
        address: address.trim(),
        items: items,
        deliveryFee: deliveryFee,
        payment: payment,
        schedule: schedule,
        scheduledStart: scheduledStart,
        createdAt: now,
        deliveryLat: deliveryLat,
        deliveryLng: deliveryLng,
        containerOption: containerOption,
      ),
    );
  });

  /// Asks a rider to collect [quantity] empty station containers, for
  /// [fee]. It runs through the same lifecycle as a delivery.
  Future<Order> createPickupRequest({
    required UserProfile user,
    required int quantity,
    required String address,
    required String schedule,
    required PaymentMethod payment,
    required int fee,
    DateTime? scheduledStart,
    double? deliveryLat,
    double? deliveryLng,
  }) => _withFriendlyErrors(() async {
    _requireRole(user, UserRole.customer);
    if (address.trim().isEmpty) {
      throw const LifecycleException('Enter a pickup address.');
    }
    if (quantity < 1) {
      throw const LifecycleException('Choose how many empties to return.');
    }
    final held = (await fetchCustomerContainerState(user.uid))
            ?.heldContainers ??
        0;
    if (quantity > held) {
      throw LifecycleException(
        'You hold $held station container${held == 1 ? '' : 's'}.',
      );
    }
    return _insertOrder(
      (id, now) => Order(
        id: id,
        customerId: user.uid,
        customerName: user.name,
        phone: user.phone,
        address: address.trim(),
        pickupQuantity: quantity,
        deliveryFee: fee,
        payment: payment,
        schedule: schedule,
        scheduledStart: scheduledStart,
        createdAt: now,
        deliveryLat: deliveryLat,
        deliveryLng: deliveryLng,
      ),
    );
  });

  /// Writes a new pending order with the next order number.
  Future<Order> _insertOrder(Order Function(String id, DateTime now) build) async {
    final counters = _db.collection('counters').doc('orders');
    late Order created;
    await _db.runTransaction((transaction) async {
      final counterSnapshot = await transaction.get(counters);
      final next = counterSnapshot.exists
          ? ((counterSnapshot.data()?['next'] as num?)?.toInt() ?? 1)
          : 1;
      final id = 'AG-${next.toString().padLeft(4, '0')}';
      final now = DateTime.now();
      created = build(id, now)..timeline[OrderStatus.pending] = now;

      transaction.set(counters, {'next': next + 1}, SetOptions(merge: true));
      transaction.set(_db.collection('orders').doc(id), created.toMap());
    });
    return created;
  }

  Future<void> changeStatus({
    required UserProfile user,
    required Order order,
    required OrderStatus to,
  }) => _withFriendlyErrors(() async {
    final reference = _db.collection('orders').doc(order.id);
    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      final fresh = _freshOrder(snapshot);
      _validateTransition(fresh, to, user);
      transaction.update(reference, {
        'status': to.name,
        'timeline.${to.name}': DateTime.now(),
      });
    });
  });

  Future<UserProfile> assignRider({
    required UserProfile user,
    required Order order,
    required String riderUid,
  }) => _withFriendlyErrors(() async {
    _requireRole(user, UserRole.owner);
    final orderReference = _db.collection('orders').doc(order.id);
    final riderReference = _db.collection('users').doc(riderUid);
    return _db.runTransaction((transaction) async {
      final orderSnapshot = await transaction.get(orderReference);
      final riderSnapshot = await transaction.get(riderReference);
      final fresh = _freshOrder(orderSnapshot);
      if (!riderSnapshot.exists || riderSnapshot.data() == null) {
        throw const LifecycleException('Choose an active rider account.');
      }
      final rider = UserProfile.fromJson({
        ...riderSnapshot.data()!,
        'uid': riderSnapshot.id,
      });
      if (!OrderLifecycle.canAssignRider(fresh, user, rider: rider)) {
        throw const LifecycleException(
          'Choose an active rider account and assign it while the order is accepted or preparing.',
        );
      }
      transaction.update(orderReference, {
        'riderUid': rider.uid,
        'rider': rider.name,
      });
      return rider;
    });
  });

  /// Customer: records the GCash reference number after paying by QR. It
  /// can be sent again (to fix a typo or after a rejection) until the owner
  /// confirms it.
  Future<void> submitGcashPayment({
    required UserProfile user,
    required Order order,
    required String reference,
  }) => _withFriendlyErrors(() async {
    _requireRole(user, UserRole.customer);
    final cleaned = normalizeGcashReference(reference);
    final problem = validateGcashReference(cleaned);
    if (problem != null) throw LifecycleException(problem);
    final orderRef = _db.collection('orders').doc(order.id);
    await _db.runTransaction((transaction) async {
      final fresh = _freshOrder(await transaction.get(orderRef));
      if (fresh.customerId != user.uid) {
        throw const LifecycleException('This is not your order.');
      }
      if (fresh.payment != PaymentMethod.gcash) {
        throw const LifecycleException('This order is not paid by GCash.');
      }
      if (fresh.status == OrderStatus.cancelled) {
        throw const LifecycleException('This order was cancelled.');
      }
      if (fresh.paymentStatus == PaymentStatus.verified) {
        throw const LifecycleException('The station already confirmed this payment.');
      }
      transaction.update(orderRef, {
        'paymentStatus': PaymentStatus.submitted.toJson(),
        'gcashReference': cleaned,
        'paymentSubmittedAt': DateTime.now(),
      });
    });
  });

  /// Owner: confirms a GCash payment after finding the reference number in
  /// the station's GCash history, or rejects it so the customer can send it
  /// again.
  Future<void> reviewGcashPayment({
    required UserProfile user,
    required Order order,
    required bool approve,
  }) => _withFriendlyErrors(() async {
    _requireRole(user, UserRole.owner);
    final reference = _db.collection('orders').doc(order.id);
    await _db.runTransaction((transaction) async {
      final fresh = _freshOrder(await transaction.get(reference));
      if (fresh.payment != PaymentMethod.gcash) {
        throw const LifecycleException('This order is not paid by GCash.');
      }
      if (fresh.paymentStatus != PaymentStatus.submitted) {
        throw const LifecycleException(
          'The customer has not sent a GCash reference number yet.',
        );
      }
      transaction.update(reference, {
        'paymentStatus':
            (approve ? PaymentStatus.verified : PaymentStatus.rejected)
                .toJson(),
        'paymentReviewedAt': DateTime.now(),
      });
    });
  });

  Future<void> cancelOrder({
    required UserProfile user,
    required Order order,
  }) => changeStatus(user: user, order: order, to: OrderStatus.cancelled);

  /// One-shot read of a customer's container counts (rider proof screen,
  /// delivery details). Returns null when the customer has no document.
  Future<CustomerContainerState?> fetchCustomerContainerState(
    String customerId,
  ) => _withFriendlyErrors(() async {
    if (customerId.isEmpty) return null;
    final snap = await _db.collection('customers').doc(customerId).get();
    if (!snap.exists || snap.data() == null) return null;
    return CustomerContainerState.fromDocument(_normalizeMap(snap.data()!));
  });

  /// Live count of station containers the customer holds (customer screens).
  Stream<int> watchHeldContainers(String customerId) => _db
      .collection('customers')
      .doc(customerId)
      .snapshots()
      .map(
        (snap) =>
            CustomerContainerState.fromDocument(snap.data()).heldContainers,
      );

  /// Completes a delivery. The order, the proof photo, the customer's
  /// container counts and the station totals are written in one transaction.
  ///
  /// Counts are written as absolute values computed from what the
  /// transaction read, so a delivery committing at the same moment forces
  /// a retry against fresh values instead of being lost. Writing
  /// `heldContainers` from the resolved value (legacy `gallons` fallback)
  /// also migrates an old customer document on its first delivery.
  ///
  /// [fallbackOption] is used only for orders placed before container
  /// tracking (no containerOption stored).
  Future<void> deliver({
    required UserProfile user,
    required Order order,
    required DeliveryProof proof,
    required Uint8List? photoBytes,
    ContainerOption? fallbackOption,
  }) => _withFriendlyErrors(() async {
    if (photoBytes != null && photoBytes.lengthInBytes > 700 * 1024) {
      throw const OrderRepositoryException(
        'The delivery photo is too large. Retake it and try again.',
      );
    }

    final orderReference = _db.collection('orders').doc(order.id);
    final photoReference = _db.collection('proofs').doc(order.id);
    final stationReference = _db.collection('stats').doc('station');
    await _db.runTransaction((transaction) async {
      // ── Reads (all before any write) ─────────────────────────────────
      final orderSnapshot = await transaction.get(orderReference);
      final fresh = _freshOrder(orderSnapshot);
      final customerUid = fresh.customerId;
      if (customerUid == null || customerUid.isEmpty) {
        throw const LifecycleException('This order has no customer profile.');
      }
      final customerReference = _db.collection('customers').doc(customerUid);
      final customerSnapshot = await transaction.get(customerReference);
      final stationSnapshot = await transaction.get(stationReference);
      final customerData = customerSnapshot.data() ?? const {};
      final customerBefore = CustomerContainerState.fromDocument(customerData);
      // The rules refuse any delivery that leaves a negative count, so say
      // why instead of failing with "Not allowed".
      if (customerBefore.heldContainers < 0) {
        throw LifecycleException(
          'This customer\'s container count is wrong '
          '(${customerBefore.heldContainers}). Ask the owner to fix it in '
          'Gallon tracking with a Correction, then try again.',
        );
      }
      final stationBefore = StationContainerState.fromDocument(
        stationSnapshot.data(),
      );

      // ── Container effect ─────────────────────────────────────────────
      // A pickup only takes empties back. Otherwise the option covers the
      // refill items, and sell items are always sold.
      final isPickup = fresh.isPickup;
      final refillQuantity = fresh.refillQuantity;
      final ContainerOption? option = isPickup
          ? null
          : fresh.containerOption ??
                fallbackOption ??
                (refillQuantity == 0
                    ? ContainerOption.buy
                    : ContainerOption.borrow);
      final containersDelivered = refillQuantity == 0
          ? 0
          : (proof.containersDelivered ?? refillQuantity);
      if (refillQuantity > 0 &&
          (containersDelivered < 1 || containersDelivered > refillQuantity)) {
        throw LifecycleException(
          'Enter 1 to $refillQuantity refill containers delivered.',
        );
      }
      final containersSold = fresh.sellQuantity;
      final emptiesCollected =
          isPickup ||
              (option == ContainerOption.borrow && containersDelivered > 0)
          ? (proof.emptiesCollected ?? proof.gallonsReturned)
          : 0;
      final DeliveryLedgerEffect effect;
      try {
        effect = isPickup
            ? computePickupEffect(
                emptiesCollected: emptiesCollected,
                customer: customerBefore,
              )
            : computeOrderDeliveryEffect(
                refillOption: option!,
                refillDelivered: containersDelivered,
                emptiesCollected: emptiesCollected,
                containersSold: containersSold,
                customer: customerBefore,
              );
      } on ContainerLedgerException catch (error) {
        throw LifecycleException(error.message);
      }
      final customerAfter = customerBefore.afterDelivery(effect);
      final stationAfter = stationBefore.afterDelivery(effect);

      final savedProof = DeliveryProof(
        photoPath: null,
        hasPhoto: photoBytes != null,
        receivedBy: proof.receivedBy.trim(),
        deliveredAt: proof.deliveredAt,
        cashCollected: proof.cashCollected,
        gallonsReturned: emptiesCollected, // legacy readers
        note: proof.note.trim(),
        containersDelivered: containersDelivered,
        emptiesCollected: emptiesCollected,
        containersSold: containersSold,
        heldDelta: effect.heldDelta,
        soldDelta: effect.soldDelta,
      );
      _validateTransition(fresh, OrderStatus.delivered, user, proof: savedProof);
      if (photoBytes == null) {
        throw const LifecycleException(
          'Add a delivery photo before completing the delivery.',
        );
      }
      final now = DateTime.now();

      // ── Writes ───────────────────────────────────────────────────────
      transaction.set(photoReference, {
        'orderId': order.id,
        'data': base64Encode(photoBytes),
        'createdAt': now,
      });
      transaction.update(orderReference, {
        'status': OrderStatus.delivered.name,
        'timeline.${OrderStatus.delivered.name}': now,
        'proof': savedProof.toMap(),
        // Snapshot the option only for orders placed before tracking.
        if (option != null && fresh.containerOption == null)
          'containerOption': option.toJson(),
      });
      transaction.set(customerReference, {
        // A pickup is not counted as an order.
        'orders':
            ((customerData['orders'] as num?)?.toInt() ?? 0) +
            (isPickup ? 0 : 1),
        'heldContainers': customerAfter.heldContainers,
        'ownContainers': customerAfter.ownContainers,
        if (option != ContainerOption.own)
          'lastContainerAt': now,
        'lastDeliveredOrderId': order.id,
      }, SetOptions(merge: true));
      transaction.set(stationReference, {
        'totalContainers': stationAfter.totalContainers,
        'withCustomers': stationAfter.withCustomers,
        'soldTotal': stationAfter.soldTotal,
        'lastDeliveredOrderId': order.id,
      }, SetOptions(merge: true));
    });
    _photoCache.remove(order.id);
  });

  Future<Map<String, String>> startTrip({
    required UserProfile user,
    required List<Order> orders,
  }) async {
    _requireRole(user, UserRole.rider);
    final skipped = <String, String>{};
    for (final order in orders) {
      try {
        await changeStatus(
          user: user,
          order: order,
          to: OrderStatus.outForDelivery,
        );
      } on LifecycleException catch (error) {
        skipped[order.id] = error.message;
      } on OrderRepositoryException catch (error) {
        skipped[order.id] = error.message;
      }
    }
    return skipped;
  }

  Future<Uint8List?> loadProofPhoto(String orderId) async {
    final cached = _photoCache[orderId];
    if (cached != null) return cached;

    final future = _fetchProofPhoto(orderId);
    _photoCache[orderId] = future;
    try {
      return await future;
    } catch (error) {
      _photoCache.remove(orderId);
      rethrow;
    }
  }

  Future<Uint8List?> _fetchProofPhoto(String orderId) async {
    try {
      final snapshot = await _db.collection('proofs').doc(orderId).get();
      final encoded = snapshot.data()?['data'] as String?;
      return encoded == null ? null : Uint8List.fromList(base64Decode(encoded));
    } on FirebaseException catch (error) {
      throw OrderRepositoryException(_friendlyMessage(error));
    } on FormatException {
      throw const OrderRepositoryException(
        'The stored delivery photo could not be read.',
      );
    }
  }

  /// Live list of the newest container adjustments.
  Stream<List<ContainerAdjustment>> watchAdjustments({int limit = 200}) => _db
      .collection('containerAdjustments')
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots()
      .map(
        (snap) => snap.docs
            .map(
              (doc) => ContainerAdjustment.fromMap(
                doc.id,
                _normalizeMap(doc.data()),
              ),
            )
            .whereType<ContainerAdjustment>()
            .toList(growable: false),
      );

  /// One-time setup of container tracking: records the opening balance
  /// (how many containers the station owns, including those customers hold)
  /// and migrates every customer from the legacy `gallons` field.
  ///
  /// In one transaction it reads every customer, writes `heldContainers`
  /// where it is missing, recomputes `withCustomers` as the sum of held
  /// containers, sets `totalContainers`, removes the stored counters that are
  /// now derived, and writes the opening adjustment. Throws if an opening
  /// balance already exists.
  /// [customerHeld] sets each customer's starting count (customer id ->
  /// station containers they hold now). Customers left out keep their stored
  /// count, or the legacy `gallons` value.
  Future<void> recordOpeningBalance({
    required UserProfile user,
    required int totalContainers,
    required String reason,
    Map<String, int> customerHeld = const {},
  }) => _withFriendlyErrors(() async {
    _requireRole(user, UserRole.owner);
    if (reason.trim().isEmpty) {
      throw const LifecycleException('A reason is required for adjustments.');
    }
    if (customerHeld.values.any((held) => held < 0)) {
      throw const LifecycleException('Counts cannot be negative.');
    }
    final customerRefs = (await _db.collection('customers').get()).docs
        .map((doc) => doc.reference)
        .toList(growable: false);
    final stationRef = _db.collection('stats').doc('station');
    final adjustmentRef = _db.collection('containerAdjustments').doc();

    await _db.runTransaction((tx) async {
      final now = DateTime.now();
      final stationSnap = await tx.get(stationRef);
      final customerSnaps = [
        for (final ref in customerRefs) await tx.get(ref),
      ];

      final stationData = stationSnap.data() ?? const <String, dynamic>{};
      int startingHeld(DocumentSnapshot<Map<String, dynamic>> snap) =>
          customerHeld[snap.id] ??
          CustomerContainerState.fromDocument(snap.data()).heldContainers;
      final heldTotal = customerSnaps.fold<int>(
        0,
        (total, snap) => total + startingHeld(snap),
      );
      final stationBefore = StationContainerState.fromDocument(stationData);
      final reconciled = StationContainerState(
        totalContainers: stationBefore.totalContainers,
        withCustomers: heldTotal,
        soldTotal: stationBefore.soldTotal,
        lostTotal: stationBefore.lostTotal,
      );
      final effect = _ledger(
        () => computeAdjustmentEffect(
          type: ContainerAdjustmentType.opening,
          quantity: totalContainers,
          station: reconciled,
          openingRecorded: stationData['openingAdjustmentId'] != null,
        ),
      );

      // Write each customer's starting count (this also migrates customers
      // that were never written with heldContainers). The overdue clock
      // starts now for anyone holding containers.
      for (final snap in customerSnaps) {
        final data = snap.data();
        if (data == null) continue;
        final held = startingHeld(snap);
        if (data['heldContainers'] == held && !customerHeld.containsKey(snap.id)) {
          continue;
        }
        tx.set(snap.reference, {
          'heldContainers': held,
          'ownContainers': (data['ownContainers'] as num?)?.toInt() ?? 0,
          if (held > 0) 'lastContainerAt': now,
        }, SetOptions(merge: true));
      }

      tx.set(adjustmentRef, {
        'type': ContainerAdjustmentType.opening.toJson(),
        'quantity': totalContainers,
        'heldDelta': effect.heldDelta,
        'totalDelta': effect.totalDelta,
        'lostDelta': effect.lostDelta,
        'customerId': null,
        'reason': reason.trim(),
        'createdBy': user.uid,
        'createdByName': user.name,
        'createdAt': now,
      });
      tx.set(stationRef, {
        'totalContainers': reconciled.afterAdjustment(effect).totalContainers,
        'withCustomers': heldTotal,
        'soldTotal': reconciled.soldTotal,
        'lostTotal': reconciled.lostTotal,
        'openingAdjustmentId': adjustmentRef.id,
        // Derived now; the stored copies are no longer maintained.
        'returnedToday': FieldValue.delete(),
        'notReturned': FieldValue.delete(),
        'lastResetDate': FieldValue.delete(),
        'heldContainersMigrated': FieldValue.delete(),
      }, SetOptions(merge: true));
    });
  });

  /// Records an owner adjustment (purchase, loss, damage, return,
  /// correction) and applies it to the station and the customer in one
  /// transaction. The adjustment document is never changed afterwards.
  Future<void> recordContainerAdjustment({
    required UserProfile user,
    required ContainerAdjustmentType type,
    required int quantity,
    required String reason,
    String? customerId,
    bool increase = true,
  }) => _withFriendlyErrors(() async {
    _requireRole(user, UserRole.owner);
    if (type == ContainerAdjustmentType.opening) {
      throw const LifecycleException(
        'Record the opening balance from the container setup.',
      );
    }
    if (reason.trim().isEmpty) {
      throw const LifecycleException('A reason is required for adjustments.');
    }
    final hasCustomer = customerId != null && customerId.isNotEmpty;
    final stationRef = _db.collection('stats').doc('station');
    final customerRef = hasCustomer
        ? _db.collection('customers').doc(customerId)
        : null;
    final adjustmentRef = _db.collection('containerAdjustments').doc();

    await _db.runTransaction((tx) async {
      final now = DateTime.now();
      // ── Reads ──────────────────────────────────────────────────────────
      final stationSnap = await tx.get(stationRef);
      final customerSnap = customerRef == null
          ? null
          : await tx.get(customerRef);
      if (customerSnap != null && !customerSnap.exists) {
        throw const LifecycleException('This customer no longer exists.');
      }
      final stationBefore = StationContainerState.fromDocument(
        stationSnap.data(),
      );
      final customerBefore = customerSnap == null
          ? null
          : CustomerContainerState.fromDocument(customerSnap.data());

      final effect = _ledger(
        () => computeAdjustmentEffect(
          type: type,
          quantity: quantity,
          station: stationBefore,
          customer: customerBefore,
          increase: increase,
        ),
      );
      final stationAfter = stationBefore.afterAdjustment(effect);

      // ── Writes ─────────────────────────────────────────────────────────
      tx.set(adjustmentRef, {
        'type': type.toJson(),
        'quantity': quantity,
        'heldDelta': effect.heldDelta,
        'totalDelta': effect.totalDelta,
        'lostDelta': effect.lostDelta,
        'customerId': hasCustomer ? customerId : null,
        if (customerSnap != null)
          'customerName': (customerSnap.data()?['name'] as String?) ?? '',
        'reason': reason.trim(),
        'createdBy': user.uid,
        'createdByName': user.name,
        'createdAt': now,
      });
      tx.set(stationRef, {
        'totalContainers': stationAfter.totalContainers,
        'withCustomers': stationAfter.withCustomers,
        'lostTotal': stationAfter.lostTotal,
      }, SetOptions(merge: true));
      if (customerRef != null && customerBefore != null) {
        tx.set(customerRef, {
          'heldContainers': customerBefore.afterAdjustment(effect).heldContainers,
          'lastContainerAt': now,
        }, SetOptions(merge: true));
      }
    });
  });

  AdjustmentLedgerEffect _ledger(AdjustmentLedgerEffect Function() compute) {
    try {
      return compute();
    } on ContainerLedgerException catch (error) {
      throw LifecycleException(error.message);
    }
  }

  Order _freshOrder(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    if (!snapshot.exists || snapshot.data() == null) {
      throw const LifecycleException('This order no longer exists.');
    }
    return Order.fromMap({
      ..._normalizeMap(snapshot.data()!),
      'id': snapshot.id,
    });
  }

  void _validateTransition(
    Order fresh,
    OrderStatus to,
    UserProfile user, {
    DeliveryProof? proof,
  }) {
    final reason = OrderLifecycle.blockReason(
      order: fresh,
      to: to,
      user: user,
      proof: proof,
    );
    if (reason != null) throw LifecycleException(reason);
  }

  void _requireRole(UserProfile user, UserRole role) {
    if (user.uid.isEmpty || user.role != role) {
      throw const LifecycleException('You are not allowed to perform this action.');
    }
  }

  Future<T> _withFriendlyErrors<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on LifecycleException {
      rethrow;
    } on OrderRepositoryException {
      rethrow;
    } on FirebaseException catch (error) {
      throw OrderRepositoryException(_friendlyMessage(error));
    }
  }

  String _friendlyMessage(FirebaseException error) => switch (error.code) {
    'permission-denied' => 'Not allowed. Check the Firestore rules.',
    'unavailable' || 'network-request-failed' =>
      'No internet connection. Try again.',
    _ => 'Could not sync orders. Try again.',
  };
}

Map<String, dynamic> _normalizeMap(Map<String, dynamic> values) =>
    values.map((key, value) => MapEntry(key, _normalizeValue(value)));

dynamic _normalizeValue(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is Map<String, dynamic>) return _normalizeMap(value);
  if (value is List) return value.map(_normalizeValue).toList(growable: false);
  return value;
}
