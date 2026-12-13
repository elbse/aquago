import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;

import 'package:aquago/main.dart';
import 'package:aquago/data/app_store.dart';
import 'package:aquago/models/container_ledger.dart';
import 'package:aquago/models/order.dart';
import 'package:aquago/models/user_profile.dart';
import 'package:aquago/models/user_role.dart';
import 'package:aquago/models/product.dart';
import 'package:aquago/screens/splash/splash_screen.dart';
import 'package:aquago/screens/customer/map_picker_screen.dart';
import 'package:aquago/screens/customer/tracking_screen.dart';
import 'package:aquago/core/utils/navigation.dart';
import 'package:aquago/services/order_repository.dart';
import 'package:aquago/widgets/aquago_mark.dart';
import 'package:aquago/widgets/address_editor_dialog.dart';
import 'package:aquago/widgets/order_timeline.dart';
import 'package:aquago/widgets/map/aqua_map.dart';

void main() {
  // Map tiles come from the network, which never loads inside a test.
  setUpAll(() => AquaMap.showTiles = false);

  testWidgets('showToast displays a dismissible modal notification', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showToast(context, 'Station information saved'),
              child: const Text('Save'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Station information saved'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('AquaGoApp widget tree builds without error', (tester) async {
    // pumpWidget without pumpAndSettle avoids the pending splash-screen timer.
    await tester.pumpWidget(const AquaGoApp());
    // The app should contain the splash screen's animated logo mark.
    expect(find.byType(AquaGoApp), findsOneWidget);
    expect(find.byType(SplashScreen), findsOneWidget);
  });

  testWidgets('map picker has MaterialLocalizations in the app route', (
    tester,
  ) async {
    await tester.pumpWidget(const AquaGoApp());
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    navigator.push<void>(
      MaterialPageRoute<void>(builder: (_) => const MapPickerScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Pin delivery location'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('address editor validates and closes without lifecycle errors', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const AddressEditorDialog(uid: 'customer-1'),
              ),
              child: const Text('Open address editor'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open address editor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(find.text('Enter a delivery address.'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(AddressEditorDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('customer tracking displays one delivery progress timeline', (
    tester,
  ) async {
    final order = Order(
      id: 'AG-0002',
      customerName: 'Customer One',
      phone: '09171234567',
      address: '12 Sample Street',
      product: kProducts.first,
      quantity: 2,
      payment: PaymentMethod.cash,
      schedule: 'Today',
      createdAt: DateTime(2026),
      customerUid: 'customer-1',
      status: OrderStatus.preparing,
    )..timeline[OrderStatus.preparing] = DateTime(2026);
    final store = AppStore(repository: _TrackingOrderRepository(order));
    final profile = UserProfile(
      uid: 'customer-1',
      name: 'Customer One',
      email: 'customer@example.com',
      phone: '09171234567',
      address: '12 Sample Street',
      role: UserRole.customer,
      createdAt: DateTime(2026),
    );
    await store.start(profile);

    await tester.pumpWidget(MaterialApp(home: TrackingScreen(store: store)));
    await tester.pump();

    expect(find.byType(OrderTimeline), findsOneWidget);
    expect(tester.takeException(), isNull);

    await store.stop();
  });

  testWidgets(
    'customer tracking shows a live rider location for out-for-delivery orders',
    (tester) async {
      final order = Order(
        id: 'AG-0003',
        customerName: 'Customer Two',
        phone: '09171234568',
        address: '24 Delivery Street',
        product: kProducts.first,
        quantity: 1,
        payment: PaymentMethod.cash,
        schedule: 'Today',
        createdAt: DateTime(2026),
        customerUid: 'customer-2',
        status: OrderStatus.outForDelivery,
        deliveryLat: 7.0768,
        deliveryLng: 125.6148,
      )..timeline[OrderStatus.outForDelivery] = DateTime(2026);
      final store = AppStore(
        repository: _TrackingOrderRepository(
          order,
          liveLocation: {
            'location': const GeoPoint(7.0718, 125.6118),
            'updatedAt': DateTime.now(),
          },
        ),
      );
      final profile = UserProfile(
        uid: 'customer-2',
        name: 'Customer Two',
        email: 'customer2@example.com',
        phone: '09171234568',
        address: '24 Delivery Street',
        role: UserRole.customer,
        createdAt: DateTime(2026),
      );
      await store.start(profile);

      await tester.pumpWidget(MaterialApp(home: TrackingScreen(store: store)));
      await tester.pump();

      expect(find.text('Rider location'), findsWidgets);
      expect(find.text('LIVE'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await store.stop();
    },
  );

  testWidgets('SplashScreen renders AquaGoMark', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    expect(find.byType(AquaGoMark), findsOneWidget);
  });

  test('AppStore uses the signed-in profile when placing an order', () async {
    final store = AppStore(repository: _TestOrderRepository());
    final profile = UserProfile(
      uid: 'google-user',
      name: 'AquaGo Google Customer',
      email: 'customer@example.com',
      phone: '09171234567',
      address: '12 Sample Street',
      role: UserRole.customer,
      createdAt: DateTime(2026),
    );
    await store.start(profile);

    final order = await store.placeOrder(
      items: [OrderItem(product: kProducts.first, quantity: 2)],
      address: store.currentUserProfile!.address,
      schedule: 'Today',
      payment: PaymentMethod.cash,
    );

    expect(order.customerName, 'AquaGo Google Customer');
    expect(order.phone, '09171234567');
    expect(order.address, '12 Sample Street');
    expect(store.myOrders, contains(order));
    await store.stop();
  });

  test(
    'AppStore preserves an order received before createOrder completes',
    () async {
      final repository = _RacingOrderRepository();
      final store = AppStore(repository: repository);
      final profile = UserProfile(
        uid: 'customer-1',
        name: 'Customer One',
        email: 'customer@example.com',
        phone: '09171234567',
        address: '12 Sample Street',
        role: UserRole.customer,
        createdAt: DateTime(2026),
      );
      await store.start(profile);

      final placedOrder = await store.placeOrder(
        items: [OrderItem(product: kProducts.first, quantity: 2)],
        address: profile.address,
        schedule: 'Today',
        payment: PaymentMethod.cash,
      );

      expect(identical(placedOrder, repository.streamedOrder), isTrue);
      expect(identical(store.orders.single, repository.streamedOrder), isTrue);
      expect(store.orders.single.status, OrderStatus.preparing);
      await store.stop();
      await repository.close();
    },
  );
}

class _TestOrderRepository extends OrderRepository {
  @override
  Stream<int> watchHeldContainers(String customerId) => Stream.value(0);

  @override
  Stream<List<Order>> watchOrders(UserProfile user) => Stream.value([]);

  @override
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
  }) async {
    final now = DateTime.now();
    return Order(
      id: 'AG-0001',
      customerName: user.name,
      phone: user.phone,
      address: address,
      items: items,
      containerOption: containerOption,
      payment: payment,
      schedule: schedule,
      createdAt: now,
      scheduledStart: scheduledStart,
      customerUid: user.uid,
      deliveryFee: deliveryFee,
    )..timeline[OrderStatus.pending] = now;
  }
}

class _TrackingOrderRepository extends OrderRepository {
  @override
  Stream<int> watchHeldContainers(String customerId) => Stream.value(0);

  _TrackingOrderRepository(this.order, {this.liveLocation});

  final Order order;
  final Map<String, dynamic>? liveLocation;

  @override
  Stream<List<Order>> watchOrders(UserProfile user) => Stream.value([order]);

  @override
  Stream<Map<String, dynamic>?> watchLiveLocation(String orderId) =>
      Stream.value(liveLocation);
}

class _RacingOrderRepository extends OrderRepository {
  @override
  Stream<int> watchHeldContainers(String customerId) => Stream.value(0);

  _RacingOrderRepository() {
    final now = DateTime.now();
    streamedOrder = Order(
      id: 'AG-0001',
      customerName: 'Customer One',
      phone: '09171234567',
      address: '12 Sample Street',
      product: kProducts.first,
      quantity: 2,
      payment: PaymentMethod.cash,
      schedule: 'Today',
      createdAt: now,
      customerUid: 'customer-1',
      status: OrderStatus.preparing,
    )..timeline[OrderStatus.preparing] = now;
  }

  final StreamController<List<Order>> _orders = StreamController<List<Order>>(
    sync: true,
  );
  late final Order streamedOrder;

  @override
  Stream<List<Order>> watchOrders(UserProfile user) => _orders.stream;

  @override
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
  }) {
    final now = DateTime.now();
    _orders.add([streamedOrder]);
    return Future.value(
      Order(
        id: streamedOrder.id,
        customerName: user.name,
        phone: user.phone,
        address: address,
        items: items,
        containerOption: containerOption,
        payment: payment,
        schedule: schedule,
        createdAt: now,
        scheduledStart: scheduledStart,
        customerUid: user.uid,
          deliveryFee: deliveryFee,
      )..timeline[OrderStatus.pending] = now,
    );
  }

  Future<void> close() => _orders.close();
}
