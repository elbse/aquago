import '../core/utils/format.dart';

class Customer {
  Customer({
    this.id = '',
    required this.name,
    required this.phone,
    required this.address,
    required this.orders,
    required this.balance,
    required this.gallons,
    this.heldContainers = 0,
    this.ownContainers = 0,
    this.lastContainerAt,
    this.lat,
    this.lng,
  });

  final String id;
  String name;
  String phone;
  String address;
  int orders;
  int balance;
  /// Legacy field — kept for backward read compatibility. New code uses heldContainers.
  int gallons;
  int heldContainers;
  int ownContainers;
  DateTime? lastContainerAt;
  double? lat;
  double? lng;

  String get initials => initialsOf(name);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'address': address,
    'orders': orders,
    'balance': balance,
    'gallons': gallons,
    'heldContainers': heldContainers,
    'ownContainers': ownContainers,
    if (lastContainerAt != null)
      'lastContainerAt': lastContainerAt!.toIso8601String(),
    if (lat != null) 'lat': lat,
    if (lng != null) 'lng': lng,
  };

  Map<String, dynamic> toMap() => {
    'name': name,
    'phone': phone,
    'address': address,
    'orders': orders,
    'balance': balance,
    'gallons': gallons,
    'heldContainers': heldContainers,
    'ownContainers': ownContainers,
    if (lastContainerAt != null) 'lastContainerAt': lastContainerAt,
    if (lat != null) 'lat': lat,
    if (lng != null) 'lng': lng,
  };

  factory Customer.fromJson(Map<String, dynamic> json) {
    // heldContainers falls back to legacy gallons field if absent
    final held = (json['heldContainers'] as num?)?.toInt() ??
        (json['gallons'] as num?)?.toInt() ??
        0;
    DateTime? lastContainerAt;
    final raw = json['lastContainerAt'];
    if (raw is DateTime) lastContainerAt = raw;
    if (raw is String) lastContainerAt = DateTime.tryParse(raw);
    return Customer(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      phone: (json['phone'] as String?) ?? '',
      address: (json['address'] as String?) ?? '',
      orders: (json['orders'] as num?)?.toInt() ?? 0,
      balance: (json['balance'] as num?)?.toInt() ?? 0,
      gallons: (json['gallons'] as num?)?.toInt() ?? 0,
      heldContainers: held,
      ownContainers: (json['ownContainers'] as num?)?.toInt() ?? 0,
      lastContainerAt: lastContainerAt,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
    );
  }

  factory Customer.fromMap(String id, Map<String, dynamic> json) =>
      Customer.fromJson({...json, 'id': id});

  void updateFrom(Customer other) {
    if (id != other.id) {
      throw ArgumentError.value(other.id, 'other.id', 'Customer IDs must match.');
    }
    name = other.name;
    phone = other.phone;
    address = other.address;
    orders = other.orders;
    balance = other.balance;
    gallons = other.gallons;
    heldContainers = other.heldContainers;
    ownContainers = other.ownContainers;
    lastContainerAt = other.lastContainerAt;
    lat = other.lat;
    lng = other.lng;
  }

  Customer copyWith({
    String? id,
    String? name,
    String? phone,
    String? address,
    int? orders,
    int? balance,
    int? gallons,
    int? heldContainers,
    int? ownContainers,
    DateTime? lastContainerAt,
    double? lat,
    double? lng,
  }) => Customer(
    id: id ?? this.id,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    address: address ?? this.address,
    orders: orders ?? this.orders,
    balance: balance ?? this.balance,
    gallons: gallons ?? this.gallons,
    heldContainers: heldContainers ?? this.heldContainers,
    ownContainers: ownContainers ?? this.ownContainers,
    lastContainerAt: lastContainerAt ?? this.lastContainerAt,
    lat: lat ?? this.lat,
    lng: lng ?? this.lng,
  );
}
