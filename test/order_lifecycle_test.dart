import 'package:flutter_test/flutter_test.dart';
import 'package:aquago/models/app_user.dart';
import 'package:aquago/models/order.dart';
import 'package:aquago/models/order_lifecycle.dart';
import 'package:aquago/models/product.dart';
import 'package:aquago/models/user_role.dart';

void main() {
  Order makeOrder({
    OrderStatus status = OrderStatus.pending,
    String? customerUid,
    String? riderUid,
  }) {
    return Order(
      id: 'AG-TEST',
      customerName: 'Test Customer',
      phone: '09170000000',
      address: 'Test Address',
      product: kProducts.first,
      quantity: 2,
      payment: PaymentMethod.cash,
      schedule: 'Today',
      createdAt: DateTime(2026),
      status: status,
      customerId: customerUid,
      riderId: riderUid,
    );
  }

  UserProfile user(
    UserRole role, {
    String uid = 'uid',
    bool active = true,
    bool onDuty = false,
  }) => UserProfile(
    uid: uid,
    name: 'Test User',
    email: 'test@example.com',
    phone: '',
    address: '',
    role: role,
    createdAt: DateTime(2026),
    active: active,
    onDuty: onDuty,
  );

  group('allowed transitions', () {
    test('all authoritative transitions are allowed', () {
      expect(
        OrderLifecycle.canTransition(
          from: OrderStatus.pending,
          to: OrderStatus.accepted,
          role: UserRole.owner,
        ),
        isTrue,
      );
      expect(
        OrderLifecycle.canTransition(
          from: OrderStatus.pending,
          to: OrderStatus.cancelled,
          role: UserRole.owner,
        ),
        isTrue,
      );
      expect(
        OrderLifecycle.canTransition(
          from: OrderStatus.pending,
          to: OrderStatus.cancelled,
          role: UserRole.customer,
        ),
        isTrue,
      );
      expect(
        OrderLifecycle.canTransition(
          from: OrderStatus.accepted,
          to: OrderStatus.preparing,
          role: UserRole.owner,
        ),
        isTrue,
      );
      expect(
        OrderLifecycle.canTransition(
          from: OrderStatus.accepted,
          to: OrderStatus.cancelled,
          role: UserRole.owner,
        ),
        isTrue,
      );
      expect(
        OrderLifecycle.canTransition(
          from: OrderStatus.preparing,
          to: OrderStatus.cancelled,
          role: UserRole.owner,
        ),
        isTrue,
      );
      expect(
        OrderLifecycle.canTransition(
          from: OrderStatus.preparing,
          to: OrderStatus.outForDelivery,
          role: UserRole.rider,
        ),
        isTrue,
      );
      expect(
        OrderLifecycle.canTransition(
          from: OrderStatus.outForDelivery,
          to: OrderStatus.delivered,
          role: UserRole.rider,
        ),
        isTrue,
      );
    });

    test('skip, backwards, wrong role, and terminal transitions fail', () {
      expect(
        OrderLifecycle.canTransition(
          from: OrderStatus.pending,
          to: OrderStatus.preparing,
          role: UserRole.owner,
        ),
        isFalse,
      );
      expect(
        OrderLifecycle.canTransition(
          from: OrderStatus.outForDelivery,
          to: OrderStatus.preparing,
          role: UserRole.owner,
        ),
        isFalse,
      );
      expect(
        OrderLifecycle.canTransition(
          from: OrderStatus.delivered,
          to: OrderStatus.cancelled,
          role: UserRole.owner,
        ),
        isFalse,
      );
      expect(
        OrderLifecycle.canTransition(
          from: OrderStatus.cancelled,
          to: OrderStatus.accepted,
          role: UserRole.owner,
        ),
        isFalse,
      );
    });
  });

  test('customer can cancel only their own pending order', () {
    final owner = user(UserRole.customer, uid: 'customer-1');
    final ownPending = makeOrder(
      status: OrderStatus.pending,
      customerUid: 'customer-1',
    );
    final otherPending = makeOrder(
      status: OrderStatus.pending,
      customerUid: 'customer-2',
    );
    final ownAccepted = makeOrder(
      status: OrderStatus.accepted,
      customerUid: 'customer-1',
    );

    expect(
      OrderLifecycle.blockReason(
        order: ownPending,
        to: OrderStatus.cancelled,
        user: owner,
      ),
      isNull,
    );
    expect(
      OrderLifecycle.blockReason(
        order: otherPending,
        to: OrderStatus.cancelled,
        user: owner,
      ),
      isNotNull,
    );
    expect(
      OrderLifecycle.blockReason(
        order: ownAccepted,
        to: OrderStatus.cancelled,
        user: owner,
      ),
      isNotNull,
    );
  });

  test('rider must be assigned for lifecycle actions', () {
    final rider = user(UserRole.rider, uid: 'rider-1');
    final assigned = makeOrder(
      status: OrderStatus.preparing,
      riderUid: 'rider-1',
    );
    final unassigned = makeOrder(
      status: OrderStatus.preparing,
      riderUid: 'rider-2',
    );

    expect(
      OrderLifecycle.blockReason(
        order: assigned,
        to: OrderStatus.outForDelivery,
        user: rider,
      ),
      isNull,
    );
    expect(
      OrderLifecycle.blockReason(
        order: unassigned,
        to: OrderStatus.outForDelivery,
        user: rider,
      ),
      contains('assigned rider'),
    );
  });

  test('rider assignment is owner-only and status-gated', () {
    final owner = user(UserRole.owner);
    final rider = user(UserRole.rider, onDuty: false);

    for (final status in [OrderStatus.accepted, OrderStatus.preparing]) {
      expect(
        OrderLifecycle.canAssignRider(makeOrder(status: status), owner),
        isTrue,
      );
    }
    for (final status in [
      OrderStatus.pending,
      OrderStatus.outForDelivery,
      OrderStatus.delivered,
      OrderStatus.cancelled,
    ]) {
      expect(
        OrderLifecycle.canAssignRider(makeOrder(status: status), owner),
        isFalse,
      );
    }
    expect(
      OrderLifecycle.canAssignRider(
        makeOrder(status: OrderStatus.accepted),
        rider,
      ),
      isFalse,
    );
    expect(
      OrderLifecycle.canAssignRider(
        makeOrder(status: OrderStatus.accepted),
        owner,
        rider: rider,
      ),
      isTrue,
    );
    expect(
      OrderLifecycle.canAssignRider(
        makeOrder(status: OrderStatus.accepted),
        owner,
        rider: user(UserRole.rider, active: false),
      ),
      isFalse,
    );
    expect(
      OrderLifecycle.canAssignRider(
        makeOrder(status: OrderStatus.accepted),
        owner,
        rider: user(UserRole.customer),
      ),
      isFalse,
    );
  });

  test('proof validation covers every requirement', () {
    DeliveryProof valid({String? photo = '/photo.jpg'}) => DeliveryProof(
      photoPath: photo,
      hasPhoto: photo != null,
      receivedBy: 'Maria',
      deliveredAt: DateTime(2026),
      cashCollected: true,
      gallonsReturned: 0,
    );

    expect(
      OrderLifecycle.proofProblem(null, PaymentMethod.cash),
      contains('photo'),
    );
    expect(
      OrderLifecycle.proofProblem(valid(photo: null), PaymentMethod.cash),
      contains('photo'),
    );
    expect(
      OrderLifecycle.proofProblem(
        DeliveryProof(
          photoPath: null,
          hasPhoto: true,
          receivedBy: 'Maria',
          deliveredAt: DateTime(2026),
          cashCollected: true,
          gallonsReturned: 0,
        ),
        PaymentMethod.cash,
      ),
      isNull,
    );
    expect(
      OrderLifecycle.proofProblem(
        DeliveryProof(
          photoPath: '/photo.jpg',
          hasPhoto: true,
          receivedBy: ' ',
          deliveredAt: DateTime(2026),
          cashCollected: true,
          gallonsReturned: 0,
        ),
        PaymentMethod.cash,
      ),
      contains('received'),
    );
    expect(
      OrderLifecycle.proofProblem(
        DeliveryProof(
          photoPath: '/photo.jpg',
          hasPhoto: true,
          receivedBy: 'Maria',
          deliveredAt: DateTime(2026),
          cashCollected: false,
          gallonsReturned: 0,
        ),
        PaymentMethod.cash,
      ),
      contains('cash'),
    );
    expect(OrderLifecycle.proofProblem(valid(), PaymentMethod.gcash), isNull);
    expect(
      OrderLifecycle.proofProblem(
        DeliveryProof(
          photoPath: '/photo.jpg',
          hasPhoto: true,
          receivedBy: 'Maria',
          deliveredAt: DateTime(2026),
          cashCollected: false,
          gallonsReturned: -1,
        ),
        PaymentMethod.gcash,
      ),
      contains('negative'),
    );
  });

  test('delivered is terminal and cannot be delivered twice', () {
    final rider = user(UserRole.rider, uid: 'rider-1');
    final delivered = makeOrder(
      status: OrderStatus.delivered,
      riderUid: 'rider-1',
    );
    final proof = DeliveryProof(
      photoPath: '/photo.jpg',
      hasPhoto: true,
      receivedBy: 'Maria',
      deliveredAt: DateTime(2026),
      cashCollected: true,
      gallonsReturned: 0,
    );

    expect(
      OrderLifecycle.blockReason(
        order: delivered,
        to: OrderStatus.delivered,
        user: rider,
        proof: proof,
      ),
      'This order is already delivered.',
    );
  });
}
