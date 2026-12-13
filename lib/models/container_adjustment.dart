import 'container_ledger.dart';

/// One immutable entry in containerAdjustments/{id}, written by the owner.
class ContainerAdjustment {
  const ContainerAdjustment({
    required this.id,
    required this.type,
    required this.quantity,
    required this.heldDelta,
    required this.totalDelta,
    required this.lostDelta,
    required this.reason,
    required this.createdBy,
    required this.createdAt,
    this.customerId,
    this.customerName,
  });

  final String id;
  final ContainerAdjustmentType type;
  final int quantity;

  /// Change to the customer's held count (and station withCustomers).
  final int heldDelta;

  /// Change to station totalContainers.
  final int totalDelta;

  /// Change to station lostTotal.
  final int lostDelta;
  final String reason;
  final String createdBy;
  final DateTime? createdAt;
  final String? customerId;
  final String? customerName;

  /// Null when the document has an unknown type.
  static ContainerAdjustment? fromMap(String id, Map<String, dynamic> data) {
    final type = ContainerAdjustmentType.fromJson(data['type'] as String?);
    if (type == null) return null;
    final createdAt = data['createdAt'];
    return ContainerAdjustment(
      id: id,
      type: type,
      quantity: (data['quantity'] as num?)?.toInt() ?? 0,
      heldDelta: (data['heldDelta'] as num?)?.toInt() ?? 0,
      totalDelta: (data['totalDelta'] as num?)?.toInt() ?? 0,
      lostDelta: (data['lostDelta'] as num?)?.toInt() ?? 0,
      reason: (data['reason'] as String?) ?? '',
      createdBy: (data['createdBy'] as String?) ?? '',
      createdAt: createdAt is DateTime ? createdAt : null,
      customerId: data['customerId'] as String?,
      customerName: data['customerName'] as String?,
    );
  }
}
