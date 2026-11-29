enum RiderVehicleType { motorcycle, tricycle, bicycle, van, other }

extension RiderVehicleTypeX on RiderVehicleType {
  String get value => name;

  String get label => switch (this) {
    RiderVehicleType.motorcycle => 'Motorcycle',
    RiderVehicleType.tricycle => 'Tricycle',
    RiderVehicleType.bicycle => 'Bicycle',
    RiderVehicleType.van => 'Van',
    RiderVehicleType.other => 'Other',
  };

  static RiderVehicleType? fromValue(String? value) {
    for (final type in RiderVehicleType.values) {
      if (type.value == value) return type;
    }
    return null;
  }
}

class RiderVehicle {
  const RiderVehicle({
    this.type,
    this.label,
    this.plateNumber,
    this.capacityGallons,
  });

  final RiderVehicleType? type;
  final String? label;
  final String? plateNumber;
  final int? capacityGallons;

  static int suggestedCapacity(RiderVehicleType? type) => switch (type) {
    RiderVehicleType.motorcycle => 4,
    RiderVehicleType.tricycle => 12,
    RiderVehicleType.bicycle => 2,
    RiderVehicleType.van => 30,
    RiderVehicleType.other || null => 5,
  };

  String? validate({bool includeCapacity = true}) {
    if ((label?.trim().length ?? 0) > 60) {
      return 'Vehicle description must be 60 characters or fewer.';
    }
    if ((plateNumber?.trim().length ?? 0) > 12) {
      return 'Plate number must be 12 characters or fewer.';
    }
    if (includeCapacity &&
        capacityGallons != null &&
        (capacityGallons! < 1 || capacityGallons! > 100)) {
      return 'Capacity must be between 1 and 100 containers.';
    }
    return null;
  }

  Map<String, dynamic> toMap() => {
    if (type != null) 'vehicleType': type!.value,
    if (label != null) 'vehicleLabel': label!.trim(),
    if (plateNumber != null) 'plateNumber': plateNumber!.trim(),
    if (capacityGallons != null) 'capacityGallons': capacityGallons,
  };

  factory RiderVehicle.fromMap(Map<String, dynamic> map) {
    final legacyLabel = map['vehicle'];
    final capacity = map['capacityGallons'];

    return RiderVehicle(
      type: RiderVehicleTypeX.fromValue(map['vehicleType'] as String?),
      label: map['vehicleLabel'] is String
          ? map['vehicleLabel'] as String
          : legacyLabel as String?,
      plateNumber: map['plateNumber'] as String?,
      capacityGallons: capacity is num && capacity == capacity.toInt()
          ? capacity.toInt()
          : null,
    );
  }
}
