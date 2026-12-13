import 'dart:typed_data';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';

/// Lookup table: Firestore string key -> IconData.
/// Add an entry here whenever a new icon is used for a product.
const Map<String, IconData> kIconLookup = {
  'water_drop': LucideIcons.droplet,
  'inventory': LucideIcons.package,
  'local_drink': LucideIcons.cupSoda,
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

  /// Picture shown on product cards (a bundled asset path).
  final String imageAsset;

  /// A photo the owner uploaded for a product they added. Kept in the
  /// station settings, so it is never written with an order.
  final Uint8List? photo;
  final bool active;

  const Product({
    this.id = '',
    required this.name,
    required this.description,
    required this.price,
    required this.icon,
    this.imageAsset = '',
    this.photo,
    this.active = true,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'price': price,
    'icon': iconKey(icon),
    if (imageAsset.isNotEmpty) 'imageAsset': imageAsset,
    'active': active,
  };

  factory Product.fromJson(Map<String, dynamic> json) => Product(
    id: (json['id'] as String?) ?? '',
    name: (json['name'] as String?) ?? '',
    description: (json['description'] as String?) ?? '',
    price: (json['price'] as num?)?.toInt() ?? 0,
    icon:
        kIconLookup[(json['icon'] as String?) ?? ''] ??
        LucideIcons.droplet,
    imageAsset: (json['imageAsset'] as String?) ?? '',
    active: (json['active'] as bool?) ?? true,
  );

  Product copyWith({
    String? id,
    String? name,
    String? description,
    int? price,
    IconData? icon,
    String? imageAsset,
    Uint8List? photo,
    bool? active,
  }) => Product(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description ?? this.description,
    price: price ?? this.price,
    icon: icon ?? this.icon,
    imageAsset: imageAsset ?? this.imageAsset,
    photo: photo ?? this.photo,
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
    icon: LucideIcons.droplet,
    imageAsset: 'assets/images/products/water_refill.png',
  ),
  Product(
    id: 'new_container',
    name: 'New 5-gallon container',
    description: 'Container with water',
    price: 180,
    icon: LucideIcons.package,
    imageAsset: 'assets/images/products/new_container.png',
  ),
  Product(
    id: 'refill_bundle',
    name: 'Refill + container',
    description: 'Best for new customers',
    price: 200,
    icon: LucideIcons.cupSoda,
    imageAsset: 'assets/images/products/refill_bundle.png',
  ),
];

/// Most products a station can have, archived ones included. Each product
/// keeps its slot for good, so orders that refer to it stay readable.
const int kMaxProducts = 8;

/// Most different products in one order. Firestore rules check the same.
const int kMaxOrderLines = 3;

/// The station's products in slot order, archived ones included. It starts
/// as [kProducts] and follows the station settings once they load, so
/// orders can turn a stored product slot back into its product.
class ProductCatalog {
  ProductCatalog._();

  static List<Product> _current = kProducts;

  static List<Product> get current => _current;

  static void update(List<Product> products) {
    _current = products.isEmpty ? kProducts : List.unmodifiable(products);
  }

  /// The slot of [product], or -1 when the station has no such product.
  static int indexOf(Product product) =>
      _current.indexWhere((item) => item.id == product.id);

  /// The product in [index]; a placeholder when settings have not loaded it.
  static Product at(int index) {
    if (index >= 0 && index < _current.length) return _current[index];
    if (index >= 0 && index < kProducts.length) return kProducts[index];
    return Product(
      id: 'product_$index',
      name: 'Product ${index + 1}',
      description: '',
      price: 0,
      icon: LucideIcons.droplet,
    );
  }
}

const int kDeliveryFee = 10;
const int kFreeDeliveryGallons = 5;
