import 'package:flutter/material.dart';

/// Lookup table: Firestore string key -> IconData.
/// Add an entry here whenever a new icon is used for a product.
const Map<String, IconData> kIconLookup = {
  'water_drop': Icons.water_drop_rounded,
  'inventory': Icons.inventory_2_rounded,
  'local_drink': Icons.local_drink_rounded,
};

/// Reverse lookup: IconData -> Firestore key.
String iconKey(IconData icon) {
  for (final entry in kIconLookup.entries) {
    if (entry.value == icon) return entry.key;
  }
  return 'water_drop'; // safe fallback
}

class Product {
  final String id;
  final String name;
  final String description;
  final int price;
  final IconData icon;
  final bool active;

  const Product({
    this.id = '',
    required this.name,
    required this.description,
    required this.price,
    required this.icon,
    this.active = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'price': price,
        'icon': iconKey(icon),
        'active': active,
      };

  factory Product.fromJson(Map<String, dynamic> json) => Product(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        description: (json['description'] as String?) ?? '',
        price: (json['price'] as num?)?.toInt() ?? 0,
        icon: kIconLookup[(json['icon'] as String?) ?? ''] ??
            Icons.water_drop_rounded,
        active: (json['active'] as bool?) ?? true,
      );

  Product copyWith({
    String? id,
    String? name,
    String? description,
    int? price,
    IconData? icon,
    bool? active,
  }) =>
      Product(
        id: id ?? this.id,
        name: name ?? this.name,
        description: description ?? this.description,
        price: price ?? this.price,
        icon: icon ?? this.icon,
        active: active ?? this.active,
      );
}

/// Default products used to seed Firestore on first run.
const List<Product> kProducts = [
  Product(
    id: 'water_refill',
    name: 'Water Refill',
    description: '5-gallon, your container',
    price: 25,
    icon: Icons.water_drop_rounded,
  ),
  Product(
    id: 'new_container',
    name: 'New 5-gallon container',
    description: 'Container with water',
    price: 180,
    icon: Icons.inventory_2_rounded,
  ),
  Product(
    id: 'refill_bundle',
    name: 'Refill + container',
    description: 'Best for new customers',
    price: 200,
    icon: Icons.local_drink_rounded,
  ),
];

const int kDeliveryFee = 10;
const int kFreeDeliveryGallons = 5;
