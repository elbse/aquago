// Pure, stateless container-tracking ledger.
// No Flutter imports, no Firebase imports. Used by the delivery transaction,
// the adjustment flow, the screens, and unit tests.
//
// Invariant kept by every effect below:
//   station.withCustomers == sum of customers' heldContainers
//   station.available     == totalContainers - withCustomers

// ── Enums ────────────────────────────────────────────────────────────────────

enum ContainerOption {
  /// Customer provides their own container. Station counts unchanged.
  own,

  /// Customer swaps station-owned containers: N full out, E empties back.
  borrow,

  /// A new container is sold with the order. Station gives up ownership.
  buy;

  String toJson() => name; // 'own' | 'borrow' | 'buy'

  static ContainerOption fromJson(String? value) => switch (value) {
    'borrow' => ContainerOption.borrow,
    'buy' => ContainerOption.buy,
    _ => ContainerOption.own,
  };

  String get label => switch (this) {
    ContainerOption.own => 'Own container',
    ContainerOption.borrow => 'Station container',
    ContainerOption.buy => 'Includes container',
  };
}

enum ContainerMode {
  /// Customer chooses own or borrow at order time.
  refill,

  /// Container is always sold (buy). No selector shown.
  sell;

  String toJson() => name; // 'refill' | 'sell'

  static ContainerMode fromJson(String? value) =>
      value == 'sell' ? ContainerMode.sell : ContainerMode.refill;
}

enum ContainerAdjustmentType {
  /// Initial station balance. Recorded once.
  opening,

  /// Station bought new containers.
  purchase,

  /// A customer's container is gone.
  loss,

  /// A customer's container is broken. Same effect as loss.
  damage,

  /// Customer returned containers without an order.
  customerReturn,

  /// Manual +/- fix, either to a customer's held count or to station stock.
  correction;

  String toJson() => this == customerReturn ? 'return' : name;

  static ContainerAdjustmentType? fromJson(String? value) => switch (value) {
    'opening' => ContainerAdjustmentType.opening,
    'purchase' => ContainerAdjustmentType.purchase,
    'loss' => ContainerAdjustmentType.loss,
    'damage' => ContainerAdjustmentType.damage,
    'return' => ContainerAdjustmentType.customerReturn,
    'correction' => ContainerAdjustmentType.correction,
    _ => null,
  };

  String get label => switch (this) {
    ContainerAdjustmentType.opening => 'Opening balance',
    ContainerAdjustmentType.purchase => 'Purchase',
    ContainerAdjustmentType.loss => 'Loss',
    ContainerAdjustmentType.damage => 'Damage',
    ContainerAdjustmentType.customerReturn => 'Customer return',
    ContainerAdjustmentType.correction => 'Correction',
  };

  /// The adjustment is about one customer's containers.
  bool get requiresCustomer =>
      this == loss || this == damage || this == customerReturn;

  /// A customer may be named (always for [requiresCustomer], optional for
  /// [correction]).
  bool get allowsCustomer => requiresCustomer || this == correction;
}

// ── State snapshots ──────────────────────────────────────────────────────────

class CustomerContainerState {
  const CustomerContainerState({
    required this.heldContainers,
    required this.ownContainers,
  });

  /// Reads a customers/{uid} document, falling back to the legacy `gallons`
  /// field when `heldContainers` has never been written.
  factory CustomerContainerState.fromDocument(Map<String, dynamic>? data) =>
      CustomerContainerState(
        heldContainers:
            _int(data?['heldContainers']) ?? _int(data?['gallons']) ?? 0,
        ownContainers: _int(data?['ownContainers']) ?? 0,
      );

  final int heldContainers;
  final int ownContainers;

  CustomerContainerState afterDelivery(DeliveryLedgerEffect effect) =>
      CustomerContainerState(
        heldContainers: heldContainers + effect.heldDelta,
        ownContainers: ownContainers + effect.ownDelta,
      );

  CustomerContainerState afterAdjustment(AdjustmentLedgerEffect effect) =>
      CustomerContainerState(
        heldContainers: heldContainers + effect.heldDelta,
        ownContainers: ownContainers,
      );
}

class StationContainerState {
  const StationContainerState({
    required this.totalContainers,
    required this.withCustomers,
    required this.soldTotal,
    required this.lostTotal,
  });

  factory StationContainerState.fromDocument(Map<String, dynamic>? data) =>
      StationContainerState(
        totalContainers: _int(data?['totalContainers']) ?? 0,
        withCustomers: _int(data?['withCustomers']) ?? 0,
        soldTotal: _int(data?['soldTotal']) ?? 0,
        lostTotal: _int(data?['lostTotal']) ?? 0,
      );

  final int totalContainers;
  final int withCustomers;
  final int soldTotal;
  final int lostTotal;

  /// Derived, never stored.
  int get available => totalContainers - withCustomers;

  StationContainerState afterDelivery(DeliveryLedgerEffect effect) =>
      StationContainerState(
        totalContainers: totalContainers + effect.stationTotalDelta,
        withCustomers: withCustomers + effect.stationWithCustomersDelta,
        soldTotal: soldTotal + effect.soldDelta,
        lostTotal: lostTotal,
      );

  StationContainerState afterAdjustment(AdjustmentLedgerEffect effect) =>
      StationContainerState(
        totalContainers: totalContainers + effect.totalDelta,
        withCustomers: withCustomers + effect.stationWithCustomersDelta,
        soldTotal: soldTotal,
        lostTotal: lostTotal + effect.lostDelta,
      );
}

// ── Effects ──────────────────────────────────────────────────────────────────

class DeliveryLedgerEffect {
  const DeliveryLedgerEffect({required this.heldDelta, required this.soldDelta});

  /// Change to customer.heldContainers (and station.withCustomers).
  final int heldDelta;

  /// Containers sold: +soldTotal, +customer.ownContainers, -totalContainers.
  final int soldDelta;

  int get ownDelta => soldDelta;
  int get stationWithCustomersDelta => heldDelta;
  int get stationTotalDelta => -soldDelta;
}

class AdjustmentLedgerEffect {
  const AdjustmentLedgerEffect({
    required this.heldDelta,
    required this.totalDelta,
    required this.lostDelta,
  });

  /// Change to the named customer's heldContainers.
  final int heldDelta;

  /// Change to station.totalContainers.
  final int totalDelta;

  /// Change to station.lostTotal.
  final int lostDelta;

  /// withCustomers always moves with the customer's held count.
  int get stationWithCustomersDelta => heldDelta;
}

// ── Exception ────────────────────────────────────────────────────────────────

class ContainerLedgerException implements Exception {
  const ContainerLedgerException(this.message);
  final String message;

  @override
  String toString() => message;
}

// ── Option helpers ───────────────────────────────────────────────────────────

/// The option the order screen starts with for the refill items: a customer
/// who holds station containers defaults to [ContainerOption.borrow].
ContainerOption defaultRefillOption({required int heldContainers}) =>
    heldContainers > 0 ? ContainerOption.borrow : ContainerOption.own;

/// The option stored on an order. It describes the refill containers
/// (own or borrow); an order with only sold containers is [ContainerOption.buy].
/// Containers on sell items are always sold, whatever the option.
ContainerOption resolveOrderContainerOption({
  required int refillQuantity,
  required ContainerOption? requested,
  required int heldContainers,
}) {
  if (refillQuantity <= 0) return ContainerOption.buy;
  if (requested == ContainerOption.own || requested == ContainerOption.borrow) {
    return requested!;
  }
  return defaultRefillOption(heldContainers: heldContainers);
}

/// How many empties the rider should collect for a borrow delivery.
/// = min(customer's held containers, containers delivered)
int expectedEmpties({
  required int heldContainers,
  required int containersDelivered,
}) => heldContainers < containersDelivered ? heldContainers : containersDelivered;

/// A customer is overdue when they hold station containers and nothing has
/// moved for more than [overdueDays] days (or no movement was ever recorded).
bool isContainerOverdue({
  required int heldContainers,
  required DateTime? lastContainerAt,
  required DateTime now,
  required int overdueDays,
}) {
  if (heldContainers <= 0) return false;
  if (lastContainerAt == null) return true;
  return now.difference(lastContainerAt) > Duration(days: overdueDays);
}

// ── Delivery computation ─────────────────────────────────────────────────────

/// The effect of delivering one order, which may mix refill containers
/// (handled by [refillOption]: own or borrow) and containers sold with sell
/// items.
///
/// [refillDelivered] full refill containers handed over, [emptiesCollected]
/// station empties taken back (borrow only), [containersSold] new containers
/// handed over with sell items.
///
/// Throws [ContainerLedgerException] when the counts break a business rule.
DeliveryLedgerEffect computeOrderDeliveryEffect({
  required ContainerOption refillOption,
  required int refillDelivered,
  required int emptiesCollected,
  required int containersSold,
  required CustomerContainerState customer,
}) {
  if (refillDelivered < 0 || containersSold < 0) {
    throw const ContainerLedgerException('Counts cannot be negative.');
  }
  if (refillDelivered + containersSold < 1) {
    throw const ContainerLedgerException(
      'At least one container must be delivered.',
    );
  }
  if (emptiesCollected < 0) {
    throw const ContainerLedgerException(
      'Empties collected cannot be negative.',
    );
  }
  final borrowing =
      refillOption == ContainerOption.borrow && refillDelivered > 0;
  if (!borrowing && emptiesCollected != 0) {
    throw const ContainerLedgerException(
      'Station empties are collected only when station containers are swapped.',
    );
  }
  if (borrowing) {
    // A customer can't hand back station containers they never had.
    final maxCollectable = customer.heldContainers + refillDelivered;
    if (emptiesCollected > maxCollectable) {
      throw ContainerLedgerException(
        'Cannot collect $emptiesCollected empties: the customer holds '
        '${customer.heldContainers} and receives $refillDelivered.',
      );
    }
  }
  return DeliveryLedgerEffect(
    heldDelta: borrowing ? refillDelivered - emptiesCollected : 0,
    soldDelta: containersSold,
  );
}

/// The effect of an empty-pickup request: the rider takes back
/// [emptiesCollected] station containers and delivers nothing. Collecting 0
/// is allowed (the customer had none ready); the fee is still charged.
///
/// Throws [ContainerLedgerException] when the customer would hand back more
/// than they hold.
DeliveryLedgerEffect computePickupEffect({
  required int emptiesCollected,
  required CustomerContainerState customer,
}) {
  if (emptiesCollected < 0) {
    throw const ContainerLedgerException(
      'Empties collected cannot be negative.',
    );
  }
  if (emptiesCollected > customer.heldContainers) {
    throw ContainerLedgerException(
      'Cannot collect $emptiesCollected empties: the customer holds '
      '${customer.heldContainers}.',
    );
  }
  return DeliveryLedgerEffect(heldDelta: -emptiesCollected, soldDelta: 0);
}

/// Single-option form: an order with one kind of container.
/// own/borrow: [containersDelivered] are refill containers; buy: they are sold.
DeliveryLedgerEffect computeDeliveryEffect({
  required ContainerOption option,
  required int containersDelivered,
  required int emptiesCollected,
  required CustomerContainerState customer,
}) {
  if (containersDelivered < 1) {
    throw const ContainerLedgerException(
      'At least one container must be delivered.',
    );
  }
  if (option == ContainerOption.own && emptiesCollected != 0) {
    throw const ContainerLedgerException(
      'No station empties are collected when the customer uses their own container.',
    );
  }
  final selling = option == ContainerOption.buy;
  return computeOrderDeliveryEffect(
    refillOption: selling ? ContainerOption.own : option,
    refillDelivered: selling ? 0 : containersDelivered,
    emptiesCollected: emptiesCollected,
    containersSold: selling ? containersDelivered : 0,
    customer: customer,
  );
}

// ── Adjustment computation ───────────────────────────────────────────────────

/// The effect of one owner adjustment.
///
/// [customer] is the named customer's current state: required for loss,
/// damage and return, optional for correction (customer correction when
/// given, station-stock correction otherwise), and not allowed otherwise.
/// [increase] gives the direction of a correction.
/// [openingRecorded] is true once an opening balance exists.
AdjustmentLedgerEffect computeAdjustmentEffect({
  required ContainerAdjustmentType type,
  required int quantity,
  required StationContainerState station,
  CustomerContainerState? customer,
  bool increase = true,
  bool openingRecorded = false,
}) {
  if (quantity < 1) {
    throw const ContainerLedgerException('Quantity must be at least 1.');
  }
  if (type.requiresCustomer && customer == null) {
    throw const ContainerLedgerException('Select the customer.');
  }
  if (!type.allowsCustomer && customer != null) {
    throw ContainerLedgerException('${type.label} is not for a customer.');
  }

  void requireHeld() {
    if (quantity > customer!.heldContainers) {
      throw ContainerLedgerException(
        'The customer holds only ${customer.heldContainers} station '
        'container${customer.heldContainers == 1 ? '' : 's'}.',
      );
    }
  }

  switch (type) {
    case ContainerAdjustmentType.opening:
      if (openingRecorded) {
        throw const ContainerLedgerException(
          'The opening balance has already been recorded.',
        );
      }
      if (quantity < station.withCustomers) {
        throw ContainerLedgerException(
          'The station owns at least the ${station.withCustomers} containers '
          'customers hold.',
        );
      }
      // Sets the total: the delta is whatever brings it to [quantity].
      return AdjustmentLedgerEffect(
        heldDelta: 0,
        totalDelta: quantity - station.totalContainers,
        lostDelta: 0,
      );

    case ContainerAdjustmentType.purchase:
      return AdjustmentLedgerEffect(
        heldDelta: 0,
        totalDelta: quantity,
        lostDelta: 0,
      );

    case ContainerAdjustmentType.loss:
    case ContainerAdjustmentType.damage:
      requireHeld();
      return AdjustmentLedgerEffect(
        heldDelta: -quantity,
        totalDelta: -quantity,
        lostDelta: quantity,
      );

    case ContainerAdjustmentType.customerReturn:
      requireHeld();
      return AdjustmentLedgerEffect(
        heldDelta: -quantity,
        totalDelta: 0,
        lostDelta: 0,
      );

    case ContainerAdjustmentType.correction:
      final signed = increase ? quantity : -quantity;
      if (customer != null) {
        if (!increase) requireHeld();
        return AdjustmentLedgerEffect(
          heldDelta: signed,
          totalDelta: 0,
          lostDelta: 0,
        );
      }
      if (!increase && quantity > station.available) {
        throw ContainerLedgerException(
          'Only ${station.available < 0 ? 0 : station.available} containers '
          'are in station stock.',
        );
      }
      return AdjustmentLedgerEffect(
        heldDelta: 0,
        totalDelta: signed,
        lostDelta: 0,
      );
  }
}

int? _int(Object? value) => (value as num?)?.toInt();
