import 'order.dart';
import 'user_profile.dart';
import 'user_role.dart';

class OrderLifecycle {
  OrderLifecycle._();

  static const Map<OrderStatus, Map<OrderStatus, Set<UserRole>>>
  transitionRoles = {
    OrderStatus.pending: {
      OrderStatus.accepted: {UserRole.owner},
      OrderStatus.cancelled: {UserRole.owner, UserRole.customer},
    },
    OrderStatus.accepted: {
      OrderStatus.preparing: {UserRole.owner},
      OrderStatus.cancelled: {UserRole.owner},
    },
    OrderStatus.preparing: {
      OrderStatus.outForDelivery: {UserRole.rider},
      OrderStatus.cancelled: {UserRole.owner},
    },
    OrderStatus.outForDelivery: {
      OrderStatus.delivered: {UserRole.rider},
    },
  };

  static const transitionMap = transitionRoles;

  static bool canTransition({
    required OrderStatus from,
    required OrderStatus to,
    required UserRole role,
  }) => transitionRoles[from]?[to]?.contains(role) ?? false;

  static List<OrderStatus> allowedNext({
    required Order order,
    required UserProfile user,
  }) => OrderStatus.values
      .where(
        (status) =>
            canTransition(from: order.status, to: status, role: user.role) &&
            _identityAllows(order: order, user: user, to: status),
      )
      .toList(growable: false);

  static String? blockReason({
    required Order order,
    required OrderStatus to,
    required UserProfile user,
    DeliveryProof? proof,
  }) {
    if (order.status == OrderStatus.delivered) {
      return 'This order is already delivered.';
    }
    if (order.status == OrderStatus.cancelled) {
      return 'This order is already cancelled.';
    }

    if (!canTransition(from: order.status, to: to, role: user.role)) {
      return _transitionBlockReason(order: order, to: to, user: user);
    }
    if (!_identityAllows(order: order, user: user, to: to)) {
      return _identityBlockReason(order: order, to: to, user: user);
    }
    if (to == OrderStatus.delivered) {
      return proofProblem(proof, order.payment);
    }
    return null;
  }

  static bool canAssignRider(
    Order order,
    UserProfile user, {
    UserProfile? rider,
  }) =>
      user.role == UserRole.owner &&
      (order.status == OrderStatus.accepted ||
          order.status == OrderStatus.preparing) &&
      (rider == null || (rider.role == UserRole.rider && rider.active));

  static String? proofProblem(DeliveryProof? proof, PaymentMethod payment) {
    if (proof == null ||
        (!proof.hasPhoto &&
            (proof.photoPath == null || proof.photoPath!.trim().isEmpty))) {
      return 'Add a delivery photo before completing the delivery.';
    }
    if (proof.receivedBy.trim().isEmpty) {
      return 'Enter who received the order.';
    }
    if (payment == PaymentMethod.cash && !proof.cashCollected) {
      return 'Confirm that cash was collected.';
    }
    if (proof.gallonsReturned < 0) {
      return 'Gallons returned cannot be negative.';
    }
    return null;
  }

  static bool _identityAllows({
    required Order order,
    required UserProfile user,
    required OrderStatus to,
  }) {
    switch (user.role) {
      case UserRole.owner:
        return true;
      case UserRole.customer:
        return to == OrderStatus.cancelled &&
            user.uid.isNotEmpty &&
            order.customerId == user.uid;
      case UserRole.rider:
        return (to == OrderStatus.outForDelivery ||
                to == OrderStatus.delivered) &&
            user.uid.isNotEmpty &&
            order.riderId == user.uid;
    }
  }

  static String _identityBlockReason({
    required Order order,
    required OrderStatus to,
    required UserProfile user,
  }) {
    if (user.role == UserRole.customer && to == OrderStatus.cancelled) {
      return 'You can cancel only an order you placed while it is pending.';
    }
    if (user.role == UserRole.rider &&
        (to == OrderStatus.outForDelivery || to == OrderStatus.delivered)) {
      return 'Only the assigned rider can update this delivery.';
    }
    return _transitionBlockReason(order: order, to: to, user: user);
  }

  static String _transitionBlockReason({
    required Order order,
    required OrderStatus to,
    required UserProfile user,
  }) {
    if (to == OrderStatus.cancelled) {
      if (user.role == UserRole.customer) {
        return 'You can cancel only your own pending order.';
      }
      if (user.role != UserRole.owner) {
        return 'Only the owner or the customer who placed the order can cancel it.';
      }
    }
    if (to == OrderStatus.outForDelivery) {
      if (user.role != UserRole.rider ||
          order.riderId != user.uid ||
          user.uid.isEmpty) {
        return 'Only the assigned rider can mark this order as out for delivery.';
      }
      return 'This order must be preparing before it can go out for delivery.';
    }
    if (to == OrderStatus.delivered) {
      if (user.role != UserRole.rider ||
          order.riderId != user.uid ||
          user.uid.isEmpty) {
        return 'Only the assigned rider can mark this order as delivered.';
      }
      return 'This order must be out for delivery before it can be marked delivered.';
    }
    if (user.role != UserRole.owner) {
      return 'Only the owner can update this order.';
    }
    return 'This order cannot move from ${order.status.label} to ${to.label}.';
  }
}

class LifecycleException implements Exception {
  const LifecycleException(this.message);

  final String message;

  @override
  String toString() => message;
}
