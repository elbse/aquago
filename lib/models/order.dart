import 'product.dart';

enum PaymentMethod { cash, gcash }

extension PaymentMethodX on PaymentMethod {
  String get label => this == PaymentMethod.cash ? 'Cash on delivery' : 'GCash';
  String get shortLabel => this == PaymentMethod.cash ? 'Cash' : 'GCash';

  String toJson() => this == PaymentMethod.cash ? 'cash' : 'gcash';

  static PaymentMethod fromJson(String? value) =>
      value == 'gcash' ? PaymentMethod.gcash : PaymentMethod.cash;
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
    'out_for_delivery' => OrderStatus.outForDelivery,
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
  });

  /// Local file path (pre-upload) or network URL (post-upload). Null for
  /// old seeded orders that never had a photo.
  final String? photoPath;
  final bool hasPhoto;
  final String receivedBy;
  final DateTime deliveredAt;
  final bool cashCollected;
  final int gallonsReturned;
  final String note;

  Map<String, dynamic> toJson() => {
    'photoPath': photoPath,
    'hasPhoto': hasPhoto || (photoPath != null && photoPath!.trim().isNotEmpty),
    'receivedBy': receivedBy,
    'deliveredAt': deliveredAt.toIso8601String(),
    'cashCollected': cashCollected,
    'gallonsReturned': gallonsReturned,
    'note': note,
  };

  factory DeliveryProof.fromJson(Map<String, dynamic> json) => DeliveryProof(
    photoPath: json['photoPath'] as String?,
    hasPhoto:
        (json['hasPhoto'] as bool?) ??
        (json['photoPath'] as String?)?.trim().isNotEmpty ??
        false,
    receivedBy: (json['receivedBy'] as String?) ?? '',
    deliveredAt: json['deliveredAt'] != null
        ? DateTime.parse(json['deliveredAt'] as String)
        : DateTime.now(),
    cashCollected: (json['cashCollected'] as bool?) ?? false,
    gallonsReturned: (json['gallonsReturned'] as num?)?.toInt() ?? 0,
    note: (json['note'] as String?) ?? '',
  );
}

class Order {
  Order({
    required this.id,
    required this.customerName,
    required this.phone,
    required this.address,
    required this.product,
    required this.quantity,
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
    int? unitPrice,
    int? deliveryFee,
  }) : customerId = customerUid ?? customerId,
       riderId = riderUid ?? riderId,
       unitPrice = unitPrice ?? product.price,
       deliveryFee =
           deliveryFee ?? (quantity >= kFreeDeliveryGallons ? 0 : kDeliveryFee);

  final String id;
  final String customerName;
  final String phone;
  final String address;
  final Product product;
  final int quantity;
  final int deliveryFee;
  final int unitPrice;
  final PaymentMethod payment;
  final String schedule;
  final DateTime createdAt;
  final DateTime? scheduledStart;
  final String notes;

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

  /// Compatibility aliases for Firestore-style field names.
  String? get customerUid => customerId;
  set customerUid(String? value) => customerId = value;
  String? get riderUid => riderId;
  set riderUid(String? value) => riderId = value;

  /// When each status was reached (used by the tracking timeline).
  final Map<OrderStatus, DateTime> timeline = {};

  int get subtotal => unitPrice * quantity;
  int get total => subtotal + deliveryFee;
  String get itemLabel => '$quantity × ${product.name}';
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
    'deliveryFee': deliveryFee,
    'unitPrice': unitPrice,
    'payment': payment.toJson(),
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
    'timeline': timeline.map(
      (k, v) => MapEntry(k.toJson(), v.toIso8601String()),
    ),
  };

  factory Order.fromJson(Map<String, dynamic> json) {
    final product = Product.fromJson(
      (json['product'] as Map<String, dynamic>?) ?? {},
    );
    final quantity = (json['quantity'] as num?)?.toInt() ?? 1;
    final order = Order(
      id: (json['id'] as String?) ?? '',
      customerName: (json['customerName'] as String?) ?? '',
      phone: (json['phone'] as String?) ?? '',
      address: (json['address'] as String?) ?? '',
      product: product,
      quantity: quantity,
      payment: PaymentMethodX.fromJson(json['payment'] as String?),
      schedule: (json['schedule'] as String?) ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      scheduledStart: _dateTimeFromJson(json['scheduledStart']),
      status: OrderStatusX.fromJson(json['status'] as String?),
      rider: json['rider'] as String?,
      riderId: (json['riderId'] as String?) ?? (json['riderUid'] as String?),
      customerId:
          (json['customerId'] as String?) ?? (json['customerUid'] as String?),
      notes: (json['notes'] as String?) ?? '',
      proof: json['proof'] != null
          ? DeliveryProof.fromJson(json['proof'] as Map<String, dynamic>)
          : null,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      unitPrice: (json['unitPrice'] as num?)?.toInt(),
      deliveryFee: (json['deliveryFee'] as num?)?.toInt(),
    );

    // Restore timeline
    final timelineMap = json['timeline'] as Map<String, dynamic>?;
    if (timelineMap != null) {
      for (final entry in timelineMap.entries) {
        final status = OrderStatusX.fromJson(entry.key);
        final time = DateTime.parse(entry.value as String);
        order.timeline[status] = time;
      }
    }

    return order;
  }
}

DateTime? _dateTimeFromJson(dynamic value) {
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}
