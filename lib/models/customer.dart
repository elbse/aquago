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
    this.lat,
    this.lng,
  });

  final String id;
  final String name;
  final String phone;
  final String address;
  int orders;
  int balance;
  int gallons;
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
        if (lat != null) 'lat': lat,
        if (lng != null) 'lng': lng,
      };

  factory Customer.fromJson(Map<String, dynamic> json) => Customer(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        phone: (json['phone'] as String?) ?? '',
        address: (json['address'] as String?) ?? '',
        orders: (json['orders'] as num?)?.toInt() ?? 0,
        balance: (json['balance'] as num?)?.toInt() ?? 0,
        gallons: (json['gallons'] as num?)?.toInt() ?? 0,
        lat: (json['lat'] as num?)?.toDouble(),
        lng: (json['lng'] as num?)?.toDouble(),
      );

  Customer copyWith({
    String? id,
    String? name,
    String? phone,
    String? address,
    int? orders,
    int? balance,
    int? gallons,
    double? lat,
    double? lng,
  }) =>
      Customer(
        id: id ?? this.id,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        address: address ?? this.address,
        orders: orders ?? this.orders,
        balance: balance ?? this.balance,
        gallons: gallons ?? this.gallons,
        lat: lat ?? this.lat,
        lng: lng ?? this.lng,
      );
}
