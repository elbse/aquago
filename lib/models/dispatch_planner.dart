import 'order.dart';
import 'user_profile.dart';

enum AssignFit { fits, overCapacity, capacityNotSet, orderBiggerThanVehicle }

class RiderLoad {
  const RiderLoad({
    required this.riderId,
    required this.riderName,
    required this.vehicleType,
    required this.capacity,
    required this.onDuty,
    required this.active,
    required this.onTheRoad,
    required this.nextTrip,
    required this.remaining,
  });

  final String riderId;
  final String riderName;
  final String? vehicleType;
  final int? capacity;
  final bool onDuty;
  final bool active;
  final int onTheRoad;
  final int nextTrip;
  final int? remaining;
}

class RiderSuggestion {
  const RiderSuggestion({
    required this.load,
    required this.fit,
    required this.reason,
    required this.isSuggested,
  });

  final RiderLoad load;
  final AssignFit fit;
  final String reason;
  final bool isSuggested;
}

class DemandSummary {
  const DemandSummary({
    required this.unassignedGallons,
    required this.availableCapacity,
    required this.shortBy,
    required this.ridersWithoutCapacity,
  });

  final int unassignedGallons;
  final int availableCapacity;
  final int shortBy;
  final int ridersWithoutCapacity;
}

RiderLoad computeLoad(UserProfile rider, List<Order> orders) {
  var onTheRoad = 0;
  var nextTrip = 0;
  for (final order in orders) {
    if (order.riderId != rider.uid) continue;
    switch (order.status) {
      case OrderStatus.outForDelivery:
        onTheRoad += order.quantity;
      case OrderStatus.accepted:
      case OrderStatus.preparing:
        nextTrip += order.quantity;
      case OrderStatus.pending:
      case OrderStatus.delivered:
      case OrderStatus.cancelled:
        break;
    }
  }
  final capacity = rider.capacityGallons;
  return RiderLoad(
    riderId: rider.uid,
    riderName: rider.displayName,
    vehicleType: rider.vehicleType,
    capacity: capacity,
    onDuty: rider.onDuty,
    active: rider.active,
    onTheRoad: onTheRoad,
    nextTrip: nextTrip,
    remaining: capacity == null ? null : capacity - nextTrip,
  );
}

AssignFit fitFor(RiderLoad load, Order order) {
  final capacity = load.capacity;
  if (capacity == null) return AssignFit.capacityNotSet;
  if (order.quantity > capacity) return AssignFit.orderBiggerThanVehicle;
  return load.nextTrip + order.quantity <= capacity
      ? AssignFit.fits
      : AssignFit.overCapacity;
}

List<RiderSuggestion> rankRiders(List<RiderLoad> loads, Order order) {
  final activeLoads = loads.where((load) => load.active).toList()
    ..sort((left, right) {
    if (left.onDuty != right.onDuty) return left.onDuty ? -1 : 1;
      final leftFit = fitFor(left, order);
      final rightFit = fitFor(right, order);
      final fitOrder = _fitRank(leftFit).compareTo(_fitRank(rightFit));
      if (fitOrder != 0) return fitOrder;
      final nextTripOrder = left.nextTrip.compareTo(right.nextTrip);
      if (nextTripOrder != 0) return nextTripOrder;
      final roadOrder = left.onTheRoad.compareTo(right.onTheRoad);
      if (roadOrder != 0) return roadOrder;
      return left.riderName.toLowerCase().compareTo(
        right.riderName.toLowerCase(),
      );
    });

  return [
    for (var index = 0; index < activeLoads.length; index++)
      RiderSuggestion(
        load: activeLoads[index],
        fit: fitFor(activeLoads[index], order),
        reason: _reason(activeLoads[index], fitFor(activeLoads[index], order), order),
        isSuggested: index == 0,
      ),
  ];
}

DemandSummary demandVsCapacity(
  List<Order> unassignedActive,
  List<RiderLoad> onDutyLoads,
) {
  final unassignedGallons = unassignedActive
      .where(
        (order) =>
            order.riderId == null &&
            (order.status == OrderStatus.accepted ||
                order.status == OrderStatus.preparing),
      )
      .fold<int>(0, (total, order) => total + order.quantity);
  final availableCapacity = onDutyLoads
      .where((load) => load.active && load.onDuty && load.capacity != null)
      .fold<int>(
        0,
        (total, load) {
          final remaining = load.remaining ?? 0;
          return total + (remaining > 0 ? remaining : 0);
        },
      );
  final ridersWithoutCapacity = onDutyLoads
      .where((load) => load.active && load.onDuty && load.capacity == null)
      .length;
  final capacityShortfall = unassignedGallons - availableCapacity;
  return DemandSummary(
    unassignedGallons: unassignedGallons,
    availableCapacity: availableCapacity,
    shortBy: capacityShortfall > 0 ? capacityShortfall : 0,
    ridersWithoutCapacity: ridersWithoutCapacity,
  );
}

List<Order> sortByUrgency(List<Order> orders) {
  final sorted = [...orders]
    ..sort((left, right) {
      final leftStart = left.scheduledStart ?? left.createdAt;
      final rightStart = right.scheduledStart ?? right.createdAt;
      final startOrder = leftStart.compareTo(rightStart);
      if (startOrder != 0) return startOrder;
      final createdOrder = left.createdAt.compareTo(right.createdAt);
      if (createdOrder != 0) return createdOrder;
      return left.id.compareTo(right.id);
    });
  return sorted;
}

int _fitRank(AssignFit fit) => fit == AssignFit.fits ? 0 : 1;

String _reason(RiderLoad load, AssignFit fit, Order order) {
  final duty = load.onDuty ? 'On duty' : 'Off duty';
  return switch (fit) {
    AssignFit.fits =>
      '$duty, fits (${load.nextTrip} of ${load.capacity} loaded)',
    AssignFit.overCapacity =>
      'Over capacity: ${load.nextTrip + order.quantity} of ${load.capacity}'
          '${load.onDuty ? '' : ' · Off duty'}',
    AssignFit.capacityNotSet =>
      '$duty, capacity not set',
    AssignFit.orderBiggerThanVehicle =>
      'Order too large: ${order.quantity} of ${load.capacity}'
          '${load.onDuty ? '' : ' · Off duty'}',
  };
}
