import 'package:cloud_firestore/cloud_firestore.dart';

import 'container_ledger.dart';
import 'product.dart';

enum PaymentMethod { cash, gcash }

extension PaymentMethodX on PaymentMethod {
  String get label => this == PaymentMethod.cash ? 'Cash on delivery' : 'GCash';
  String get shortLabel => this == PaymentMethod.cash ? 'Cash' : 'GCash';

  String toJson() => this == PaymentMethod.cash ? 'cash' : 'gcash';

  static PaymentMethod fromJson(String? value) =>
      value == 'gcash' ? PaymentMethod.gcash : PaymentMethod.cash;
}

/// Where a GCash payment stands. The customer pays by scanning the
/// station's QR code and sends the GCash reference number; the owner checks
/// it against their GCash history. Orders without the field are unpaid.
enum PaymentStatus { unpaid, submitted, verified, rejected }

extension PaymentStatusX on PaymentStatus {
  String get label => switch (this) {
    PaymentStatus.unpaid => 'Not paid yet',
    PaymentStatus.submitted => 'Waiting for station to confirm',
    PaymentStatus.verified => 'Paid',
    PaymentStatus.rejected => 'Payment not found, send again',
  };

  String toJson() => name;

  static PaymentStatus fromJson(String? value) => PaymentStatus.values
      .firstWhere((status) => status.name == value,
          orElse: () => PaymentStatus.unpaid);
}

enum OrderStatus {
  pending,
  accepted,
  preparing,
  outForDelivery,
  delivered,
  cancelled,
}

extension OrderStatusX on OrderStatus {
  String get label => switch (this) {
    OrderStatus.pending => 'Pending',
    OrderStatus.accepted => 'Accepted',
    OrderStatus.preparing => 'Preparing',
    OrderStatus.outForDelivery => 'Out for delivery',
    OrderStatus.delivered => 'Delivered',
    OrderStatus.cancelled => 'Cancelled',
  };

  String toJson() => switch (this) {
    OrderStatus.pending => 'pending',
    OrderStatus.accepted => 'accepted',
    OrderStatus.preparing => 'preparing',
    OrderStatus.outForDelivery => 'out_for_delivery',
    OrderStatus.delivered => 'delivered',
    OrderStatus.cancelled => 'cancelled',
  };

  static OrderStatus fromJson(String? value) => switch (value) {
    'accepted' => OrderStatus.accepted,
    'preparing' => OrderStatus.preparing,
    'out_for_delivery' || 'outForDelivery' => OrderStatus.outForDelivery,
    'delivered' => OrderStatus.delivered,
    'cancelled' => OrderStatus.cancelled,
    _ => OrderStatus.pending,
  };
}

/// What the rider records when an order is handed over.
class DeliveryProof {
  const DeliveryProof({
    required this.photoPath,
    required this.receivedBy,
    required this.deliveredAt,
    required this.cashCollected,
    required this.gallonsReturned,
    this.note = '',
    this.hasPhoto = false,
    this.containersDelivered,
    this.emptiesCollected,
    this.heldDelta,
    this.soldDelta,
    this.containersSold,
  });

  /// Local file path before upload. Remote photos are loaded by order ID.
  final String? photoPath;
  final bool hasPhoto;
  final String receivedBy;
  final DateTime deliveredAt;
  final bool cashCollected;
  /// Legacy backward-compat field. New code uses emptiesCollected.
  final int gallonsReturned;
  final String note;

  /// Container counts and their computed effect, recorded at delivery.
  /// Null on proofs written before container tracking existed.
  /// Refill containers handed over (own or borrow).
  final int? containersDelivered;
  final int? emptiesCollected;
  final int? heldDelta;
  final int? soldDelta;

  /// New containers handed over with sell items.
  final int? containersSold;

  Map<String, dynamic> toJson() => {
    'photoPath': photoPath,
    'hasPhoto': hasPhoto || (photoPath != null && photoPath!.trim().isNotEmpty),
    'receivedBy': receivedBy,
    'deliveredAt': deliveredAt.toIso8601String(),
    'cashCollected': cashCollected,
    'gallonsReturned': gallonsReturned,
    'note': note,
    if (containersDelivered != null) 'containersDelivered': containersDelivered,
    if (emptiesCollected != null) 'emptiesCollected': emptiesCollected,
    if (heldDelta != null) 'heldDelta': heldDelta,
    if (soldDelta != null) 'soldDelta': soldDelta,
    if (containersSold != null) 'containersSold': containersSold,
  };

  Map<String, dynamic> toMap() => {
    'receivedBy': receivedBy,
    'deliveredAt': deliveredAt,
    'cashCollected': cashCollected,
    'gallonsReturned': gallonsReturned,
    'note': note,
    'hasPhoto': hasPhoto || (photoPath != null && photoPath!.trim().isNotEmpty),
    if (containersDelivered != null) 'containersDelivered': containersDelivered,
    if (emptiesCollected != null) 'emptiesCollected': emptiesCollected,
    if (heldDelta != null) 'heldDelta': heldDelta,
    if (soldDelta != null) 'soldDelta': soldDelta,
    if (containersSold != null) 'containersSold': containersSold,
  };

  factory DeliveryProof.fromMap(Map<String, dynamic> json) => DeliveryProof(
    photoPath: json['photoPath'] as String?,
    hasPhoto:
        (json['hasPhoto'] as bool?) ??
        (json['photoPath'] as String?)?.trim().isNotEmpty ??
        false,
    receivedBy: (json['receivedBy'] as String?) ?? '',
    deliveredAt: json['deliveredAt'] != null
        ? _dateTimeFromValue(json['deliveredAt']) ?? DateTime.now()
        : DateTime.now(),
    cashCollected: (json['cashCollected'] as bool?) ?? false,
    gallonsReturned: (json['gallonsReturned'] as num?)?.toInt() ?? 0,
    note: (json['note'] as String?) ?? '',
    containersDelivered: (json['containersDelivered'] as num?)?.toInt(),
    emptiesCollected: (json['emptiesCollected'] as num?)?.toInt(),
    heldDelta: (json['heldDelta'] as num?)?.toInt(),
    soldDelta: (json['soldDelta'] as num?)?.toInt(),
    containersSold: (json['containersSold'] as num?)?.toInt(),
  );

  factory DeliveryProof.fromJson(Map<String, dynamic> json) =>
      DeliveryProof.fromMap(json);
}

/// One product line of an order, with its own quantity and price snapshot.
class OrderItem {
  OrderItem({
    required this.product,
    required this.quantity,
    int? unitPrice,
    ContainerMode? containerMode,
  }) : unitPrice = unitPrice ?? product.price,
       containerMode = containerMode ?? defaultContainerModeFor(product);

  final Product product;
  final int quantity;
  final int unitPrice;

  /// Snapshot of the product's setting when the order was placed:
  /// refill items use the order's container option, sell items are sold.
  final ContainerMode containerMode;

  int get productIndex => kProducts.indexWhere((item) => item.id == product.id);
  int get subtotal => unitPrice * quantity;
  String get label => '$quantity × ${product.name}';
  bool get sellsContainers => containerMode == ContainerMode.sell;

  OrderItem copyWith({int? quantity, int? unitPrice}) => OrderItem(
    product: product,
    quantity: quantity ?? this.quantity,
    unitPrice: unitPrice ?? this.unitPrice,
    containerMode: containerMode,
  );

  Map<String, dynamic> toMap() => {
    'productIndex': productIndex,
    'quantity': quantity,
    'unitPrice': unitPrice,
    'containerMode': containerMode.toJson(),
  };

  Map<String, dynamic> toJson() => {
    'product': product.toJson(),
    'quantity': quantity,
    'unitPrice': unitPrice,
    'containerMode': containerMode.toJson(),
  };

  factory OrderItem.fromMap(Map<String, dynamic> json) {
    final index = (json['productIndex'] as num?)?.toInt();
    final raw = json['product'];
    final product = index != null && index >= 0 && index < kProducts.length
        ? kProducts[index]
        : Product.fromJson(raw is Map<String, dynamic> ? raw : const {});
    return OrderItem(
      product: product,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      unitPrice: (json['unitPrice'] as num?)?.toInt(),
      containerMode: json['containerMode'] is String
          ? ContainerMode.fromJson(json['containerMode'] as String)
          : null,
    );
  }

  /// The station default: the plain refill is a refill product, the others
  /// include a container.
  static ContainerMode defaultContainerModeFor(Product product) {
    final index = kProducts.indexWhere((item) => item.id == product.id);
    return index <= 0 ? ContainerMode.refill : ContainerMode.sell;
  }
}

class Order {
  Order({
    required this.id,
    required this.customerName,
    required this.phone,
    required this.address,
    Product? product,
    int? quantity,
    List<OrderItem>? items,
    required this.payment,
    required this.schedule,
    required this.createdAt,
    this.status = OrderStatus.pending,
    this.rider,
    this.notes = '',
    this.proof,
    this.scheduledStart,
    String? customerId,
    String? riderId,
    String? customerUid,
    String? riderUid,
    this.lat,
    this.lng,
    this.deliveryLat,
    this.deliveryLng,
    int? unitPrice,
    int? deliveryFee,
    this.containerOption,
    this.pickupQuantity = 0,
    this.paymentStatus = PaymentStatus.unpaid,
    this.gcashReference,
  }) : assert(
         (items != null && items.isNotEmpty) ||
             product != null ||
             pickupQuantity > 0,
         'An order needs items, a product, or empties to pick up.',
       ),
       items = List.unmodifiable(
         items != null && items.isNotEmpty
             ? items
             : product == null
             ? const <OrderItem>[]
             : [
                 OrderItem(
                   product: product,
                   quantity: quantity ?? 1,
                   unitPrice: unitPrice,
                   containerMode: _legacyMode(product, containerOption),
                 ),
               ],
       ),
       customerId = customerUid ?? customerId,
       riderId = riderUid ?? riderId,
       deliveryFee =
           deliveryFee ??
           (_total(items, quantity) >= kFreeDeliveryGallons ? 0 : kDeliveryFee);

  static int _total(List<OrderItem>? items, int? quantity) =>
      items != null && items.isNotEmpty
      ? items.fold<int>(0, (total, item) => total + item.quantity)
      : (quantity ?? 1);

  /// Single-product orders from before item lists: a stored option says
  /// whether the container was sold; otherwise use the station default.
  static ContainerMode _legacyMode(Product product, ContainerOption? option) =>
      switch (option) {
        ContainerOption.buy => ContainerMode.sell,
        ContainerOption.own || ContainerOption.borrow => ContainerMode.refill,
        null => OrderItem.defaultContainerModeFor(product),
      };

  final String id;
  String customerName;
  String phone;
  String address;

  /// Product lines, at most one per product. Empty for a pickup.
  List<OrderItem> items;

  /// Empty station containers the customer asked the rider to collect.
  /// Non-zero only for a pickup request, which has no items and charges
  /// the station's pickup fee as its delivery fee.
  int pickupQuantity;
  bool get isPickup => pickupQuantity > 0;
  int deliveryFee;
  PaymentMethod payment;

  /// GCash only: unpaid until the customer sends a reference number.
  PaymentStatus paymentStatus;

  /// GCash only: the reference number from the customer's GCash receipt.
  String? gcashReference;

  bool get isGcashPaid =>
      payment == PaymentMethod.gcash &&
      paymentStatus == PaymentStatus.verified;

  /// The customer still has to pay (or pay again) by GCash.
  bool get needsGcashPayment =>
      payment == PaymentMethod.gcash &&
      status != OrderStatus.cancelled &&
      (paymentStatus == PaymentStatus.unpaid ||
          paymentStatus == PaymentStatus.rejected);

  /// One line for lists and detail rows, e.g. "GCash · Paid".
  String get paymentSummary => payment == PaymentMethod.cash
      ? payment.label
      : 'GCash · ${paymentStatus.label}';
  String schedule;
  DateTime createdAt;
  DateTime? scheduledStart;
  String notes;

  /// Firebase Auth UID of the customer — used for Firestore security rules.
  String? customerId;

  /// Firebase Auth UID of the assigned rider.
  String? riderId;

  OrderStatus status;
  String? rider;
  DeliveryProof? proof;

  /// Geographic coordinates of the delivery address.
  double? lat;
  double? lng;
  double? deliveryLat;
  double? deliveryLng;

  /// Chosen when the order is placed. Null for orders placed before
  /// container tracking; those are never recomputed.
  ContainerOption? containerOption;

  /// Delivery-time container counts, stored in the proof.
  int? get containersDelivered => proof?.containersDelivered;
  int? get emptiesCollected => proof?.emptiesCollected;
  int? get heldDelta => proof?.heldDelta;
  int? get soldDelta => proof?.soldDelta;

  bool get hasDeliveryPin =>
      deliveryLat != null && deliveryLng != null;

  /// Compatibility aliases for Firestore-style field names.
  String? get customerUid => customerId;
  set customerUid(String? value) => customerId = value;
  String? get riderUid => riderId;
  set riderUid(String? value) => riderId = value;

  /// When each status was reached (used by the tracking timeline).
  final Map<OrderStatus, DateTime> timeline = {};

  /// First line; for single-product orders this is the product. A pickup
  /// has no lines and reports the first catalogue product.
  Product get product => items.isEmpty ? kProducts.first : items.first.product;
  int get unitPrice => items.isEmpty ? 0 : items.first.unitPrice;

  /// Total containers in the order (capacity, delivery fee).
  int get quantity => items.fold<int>(0, (total, item) => total + item.quantity);

  /// Containers on refill items (own or borrow, per [containerOption]).
  int get refillQuantity => items
      .where((item) => !item.sellsContainers)
      .fold<int>(0, (total, item) => total + item.quantity);

  /// New containers sold with sell items.
  int get sellQuantity => items
      .where((item) => item.sellsContainers)
      .fold<int>(0, (total, item) => total + item.quantity);

  int get subtotal => items.fold<int>(0, (total, item) => total + item.subtotal);
  int get total => subtotal + deliveryFee;
  String get itemLabel => isPickup
      ? 'Pick up $pickupQuantity empt${pickupQuantity == 1 ? 'y' : 'ies'}'
      : items.map((item) => item.label).join(', ');

  /// Short size line for lists: containers carried, or empties to collect.
  String get loadLabel => isPickup
      ? 'Pickup · $pickupQuantity empt${pickupQuantity == 1 ? 'y' : 'ies'}'
      : '$quantity container${quantity == 1 ? '' : 's'}';
  bool get isActive =>
      status != OrderStatus.delivered && status != OrderStatus.cancelled;

  void seedTimeline() {
    const offsets = {
      OrderStatus.pending: 0,
      OrderStatus.accepted: 2,
      OrderStatus.preparing: 8,
      OrderStatus.outForDelivery: 23,
      OrderStatus.delivered: 36,
    };
    for (final entry in offsets.entries) {
      final reached = status == OrderStatus.cancelled
          ? entry.key == OrderStatus.pending
          : entry.key.index <= status.index;
      if (reached) {
        timeline[entry.key] = createdAt.add(Duration(minutes: entry.value));
      }
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'customerName': customerName,
    'phone': phone,
    'address': address,
    'product': product.toJson(),
    'quantity': quantity,
    'items': items.map((item) => item.toJson()).toList(growable: false),
    'deliveryFee': deliveryFee,
    'unitPrice': unitPrice,
    'payment': payment.toJson(),
    'paymentStatus': paymentStatus.toJson(),
    if (gcashReference != null) 'gcashReference': gcashReference,
    'schedule': schedule,
    'createdAt': createdAt.toIso8601String(),
    if (scheduledStart != null)
      'scheduledStart': scheduledStart!.toIso8601String(),
    'status': status.toJson(),
    'rider': rider,
    'riderId': riderId,
    'riderUid': riderId,
    'customerId': customerId,
    'customerUid': customerId,
    'notes': notes,
    'proof': proof?.toJson(),
    if (lat != null) 'lat': lat,
    if (lng != null) 'lng': lng,
    if (deliveryLat != null) 'deliveryLat': deliveryLat,
    if (deliveryLng != null) 'deliveryLng': deliveryLng,
    if (containerOption != null) 'containerOption': containerOption!.toJson(),
    if (isPickup) 'kind': 'pickup',
    if (isPickup) 'pickupQuantity': pickupQuantity,
    'timeline': timeline.map(
      (k, v) => MapEntry(k.toJson(), v.toIso8601String()),
    ),
  };

  Map<String, dynamic> toMap() => {
    'id': id,
    'customerUid': customerId,
    'customerName': customerName,
    'phone': phone,
    'address': address,
    // Item lines are the source of truth; the totals let rules check them
    // and keep list screens and older readers simple.
    'items': items.map((item) => item.toMap()).toList(growable: false),
    if (!isPickup) 'productIndex': items.first.productIndex,
    'quantity': quantity,
    'refillQuantity': refillQuantity,
    'sellQuantity': sellQuantity,
    if (!isPickup) 'unitPrice': unitPrice,
    if (isPickup) 'kind': 'pickup',
    if (isPickup) 'pickupQuantity': pickupQuantity,
    'deliveryFee': deliveryFee,
    'payment': payment.toJson(),
    'schedule': schedule,
    if (scheduledStart != null) 'scheduledStart': scheduledStart,
    'createdAt': createdAt,
    'status': status.name,
    'riderUid': riderId,
    'rider': rider,
    'notes': notes,
    'timeline': timeline.map(
      (key, value) => MapEntry(key.name, value),
    ),
    if (proof != null) 'proof': proof!.toMap(),
    if (lat != null) 'lat': lat,
    if (lng != null) 'lng': lng,
    if (deliveryLat != null && deliveryLng != null)
      'deliveryLocation': GeoPoint(deliveryLat!, deliveryLng!),
    if (containerOption != null) 'containerOption': containerOption!.toJson(),
  };

  factory Order.fromJson(Map<String, dynamic> json) => Order.fromMap(json);

  factory Order.fromMap(Map<String, dynamic> json) {
    final oldProduct = json['product'] as Map<String, dynamic>?;
    final productIndex = (json['productIndex'] as num?)?.toInt();
    final product = productIndex != null &&
            productIndex >= 0 &&
            productIndex < kProducts.length
        ? kProducts[productIndex]
        : Product.fromJson(oldProduct ?? const {});
    final quantity = (json['quantity'] as num?)?.toInt() ?? 1;
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map((item) => OrderItem.fromMap(Map<String, dynamic>.from(item)))
              .toList()
        : null;
    final deliveryLocation = json['deliveryLocation'];
    final deliveryGeo = deliveryLocation is GeoPoint ? deliveryLocation : null;
    final pickupQuantity = json['kind'] == 'pickup'
        ? ((json['pickupQuantity'] as num?)?.toInt() ?? 1).clamp(1, 1 << 20)
        : 0;
    final order = Order(
      id: (json['id'] as String?) ?? '',
      customerName: (json['customerName'] as String?) ?? '',
      phone: (json['phone'] as String?) ?? '',
      address: (json['address'] as String?) ?? '',
      product: pickupQuantity > 0 ? null : product,
      pickupQuantity: pickupQuantity,
      quantity: quantity,
      items: items,
      payment: PaymentMethodX.fromJson(json['payment'] as String?),
      schedule: (json['schedule'] as String?) ?? '',
      createdAt: _dateTimeFromValue(json['createdAt']) ?? DateTime.now(),
      scheduledStart: _dateTimeFromValue(json['scheduledStart']),
      status: OrderStatusX.fromJson(json['status'] as String?),
      rider: json['rider'] as String?,
      riderId: (json['riderId'] as String?) ?? (json['riderUid'] as String?),
      customerId:
          (json['customerId'] as String?) ?? (json['customerUid'] as String?),
      notes: (json['notes'] as String?) ?? '',
      proof: json['proof'] != null
          ? DeliveryProof.fromMap(json['proof'] as Map<String, dynamic>)
          : null,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      deliveryLat: deliveryGeo?.latitude ??
          (json['deliveryLat'] as num?)?.toDouble() ??
          (json['lat'] as num?)?.toDouble(),
      deliveryLng: deliveryGeo?.longitude ??
          (json['deliveryLng'] as num?)?.toDouble() ??
          (json['lng'] as num?)?.toDouble(),
      unitPrice: (json['unitPrice'] as num?)?.toInt(),
      deliveryFee: (json['deliveryFee'] as num?)?.toInt(),
      containerOption: json['containerOption'] is String
          ? ContainerOption.fromJson(json['containerOption'] as String)
          : null,
      paymentStatus: PaymentStatusX.fromJson(json['paymentStatus'] as String?),
      gcashReference: json['gcashReference'] as String?,
    );

    final timelineMap = json['timeline'] as Map<String, dynamic>?;
    if (timelineMap != null) {
      for (final entry in timelineMap.entries) {
        final status = OrderStatusX.fromJson(entry.key);
        final time = _dateTimeFromValue(entry.value);
        if (time != null) order.timeline[status] = time;
      }
    }

    return order;
  }

  void updateFrom(Order other) {
    if (id != other.id) {
      throw ArgumentError.value(other.id, 'other.id', 'Order IDs must match.');
    }
    customerName = other.customerName;
    phone = other.phone;
    address = other.address;
    items = other.items;
    deliveryFee = other.deliveryFee;
    payment = other.payment;
    paymentStatus = other.paymentStatus;
    gcashReference = other.gcashReference;
    schedule = other.schedule;
    createdAt = other.createdAt;
    scheduledStart = other.scheduledStart;
    notes = other.notes;
    customerId = other.customerId;
    riderId = other.riderId;
    status = other.status;
    rider = other.rider;
    proof = other.proof;
    lat = other.lat;
    lng = other.lng;
    deliveryLat = other.deliveryLat;
    deliveryLng = other.deliveryLng;
    containerOption = other.containerOption;
    pickupQuantity = other.pickupQuantity;
    timeline
      ..clear()
      ..addAll(other.timeline);
  }
}

DateTime? _dateTimeFromValue(dynamic value) {
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}
