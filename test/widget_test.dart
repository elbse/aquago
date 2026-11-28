import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aquago/main.dart';
import 'package:aquago/data/app_store.dart';
import 'package:aquago/models/order.dart';
import 'package:aquago/models/user_profile.dart';
import 'package:aquago/models/user_role.dart';
import 'package:aquago/models/product.dart';
import 'package:aquago/screens/splash/splash_screen.dart';
import 'package:aquago/widgets/aquago_mark.dart';

void main() {
  testWidgets('AquaGoApp widget tree builds without error', (tester) async {
    // pumpWidget without pumpAndSettle avoids the pending splash-screen timer.
    await tester.pumpWidget(const AquaGoApp());
    // The app should contain the splash screen's animated logo mark.
    expect(find.byType(AquaGoApp), findsOneWidget);
    expect(find.byType(SplashScreen), findsOneWidget);
  });

  testWidgets('SplashScreen renders AquaGoMark', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    expect(find.byType(AquaGoMark), findsOneWidget);
  });

  test('AppStore uses the signed-in profile when placing an order', () {
    final store = AppStore.instance;
    store.setCurrentUserProfile(
      UserProfile(
        uid: 'google-user',
        name: 'AquaGo Google Customer',
        email: 'customer@example.com',
        phone: '09171234567',
        address: '12 Sample Street',
        role: UserRole.customer,
        createdAt: DateTime(2026),
      ),
    );

    final order = store.placeOrder(
      product: kProducts.first,
      quantity: 2,
      address: store.currentUserProfile!.address,
      schedule: 'Today',
      payment: PaymentMethod.cash,
    );

    expect(order.customerName, 'AquaGo Google Customer');
    expect(order.phone, '09171234567');
    expect(order.address, '12 Sample Street');
    expect(store.myOrders, contains(order));
    store.setCurrentUserProfile(null);
  });
}
