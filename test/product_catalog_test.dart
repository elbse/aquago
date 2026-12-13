import 'dart:convert';
import 'dart:typed_data';

import 'package:aquago/models/container_ledger.dart';
import 'package:aquago/models/order.dart';
import 'package:aquago/models/product.dart';
import 'package:aquago/models/station_settings.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _builtIn(int price, String mode) => {
  'price': price,
  'available': true,
  'containerMode': mode,
};

void main() {
  tearDown(() => ProductCatalog.update(kProducts));

  test('settings without products list the three built-in products', () {
    final settings = StationSettings.fromJson({'name': 'Station'});
    expect(settings.catalog.map((p) => p.id), [
      'water_refill',
      'new_container',
      'refill_bundle',
    ]);
    expect(settings.catalog.first.price, kProducts.first.price);
    expect(settings.catalog.every((p) => p.active), isTrue);
  });

  test('an added product and an archived one are read in slot order', () {
    final photo = Uint8List.fromList([1, 2, 3]);
    final settings = StationSettings.fromJson({
      'products': [
        _builtIn(25, 'refill'),
        _builtIn(180, 'sell'),
        {..._builtIn(200, 'sell'), 'archived': true},
        {
          ..._builtIn(40, 'refill'),
          'id': 'custom_1',
          'name': 'Slim refill',
          'description': '3 gallons',
          'photo': base64Encode(photo),
        },
      ],
    });
    final catalog = settings.catalog;

    expect(catalog, hasLength(4));
    expect(catalog[2].name, 'Refill + container');
    expect(catalog[2].active, isFalse, reason: 'archived');
    expect(settings.products[2].isOffered, isFalse);
    expect(catalog[3].id, 'custom_1');
    expect(catalog[3].name, 'Slim refill');
    expect(catalog[3].description, '3 gallons');
    expect(catalog[3].price, 40);
    expect(catalog[3].photo, photo);
    expect(settings.products[3].containerMode, ContainerMode.refill);
  });

  test('an added product round-trips; built-in ones store no name', () {
    final added = StationProduct(
      id: 'custom_2',
      name: 'Gallon cap',
      price: 15,
      available: true,
      containerMode: ContainerMode.sell,
      photo: Uint8List.fromList([9, 8]),
      archived: true,
    );
    final back = StationProduct.fromJson(added.toJson());
    expect(back.id, 'custom_2');
    expect(back.name, 'Gallon cap');
    expect(back.photo, [9, 8]);
    expect(back.archived, isTrue);
    expect(back.containerMode, ContainerMode.sell);

    final builtIn = const StationProduct(price: 25, available: true).toJson();
    expect(builtIn.keys, ['price', 'available', 'containerMode']);
  });

  test('no more than kMaxProducts slots are read', () {
    final settings = StationSettings.fromJson({
      'products': [for (var i = 0; i < 12; i++) _builtIn(10, 'refill')],
    });
    expect(settings.products, hasLength(kMaxProducts));
  });

  test('orders turn a stored slot back into the added product', () {
    final settings = StationSettings.fromJson({
      'products': [
        _builtIn(25, 'refill'),
        _builtIn(180, 'sell'),
        _builtIn(200, 'sell'),
        {..._builtIn(40, 'refill'), 'id': 'custom_1', 'name': 'Slim refill'},
      ],
    });
    ProductCatalog.update(settings.catalog);

    final item = OrderItem.fromMap({
      'productIndex': 3,
      'quantity': 2,
      'unitPrice': 40,
      'containerMode': 'refill',
    });
    expect(item.product.name, 'Slim refill');
    expect(item.productIndex, 3);
    expect(item.toMap()['productIndex'], 3);
  });

  test('a slot the catalog does not have yet reads as a placeholder', () {
    expect(ProductCatalog.at(5).name, 'Product 6');
    expect(ProductCatalog.at(1).id, 'new_container');
  });
}
