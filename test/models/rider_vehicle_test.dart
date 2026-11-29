import 'package:flutter_test/flutter_test.dart';

import 'package:aquago/models/rider_vehicle.dart';

void main() {
  group('RiderVehicle serialization', () {
    test('reads legacy vehicle fields without capacity', () {
      final vehicle = RiderVehicle.fromMap({
        'vehicle': 'Honda XRM 125, blue',
        'plateNumber': 'ABC123',
      });

      expect(vehicle.type, isNull);
      expect(vehicle.label, 'Honda XRM 125, blue');
      expect(vehicle.plateNumber, 'ABC123');
      expect(vehicle.capacityGallons, isNull);
    });

    test('an empty new label takes precedence over the legacy label', () {
      final vehicle = RiderVehicle.fromMap({
        'vehicle': 'Old description',
        'vehicleLabel': '',
      });

      expect(vehicle.label, '');
    });

    test('reads and writes current vehicle fields', () {
      final vehicle = RiderVehicle.fromMap({
        'vehicleType': 'tricycle',
        'vehicleLabel': 'Blue tricycle',
        'plateNumber': 'XYZ123',
        'capacityGallons': 12,
      });

      expect(vehicle.type, RiderVehicleType.tricycle);
      expect(vehicle.toMap(), {
        'vehicleType': 'tricycle',
        'vehicleLabel': 'Blue tricycle',
        'plateNumber': 'XYZ123',
        'capacityGallons': 12,
      });
    });

    test('missing fields are allowed and omitted from serialization', () {
      final vehicle = RiderVehicle.fromMap({});

      expect(vehicle.type, isNull);
      expect(vehicle.label, isNull);
      expect(vehicle.plateNumber, isNull);
      expect(vehicle.capacityGallons, isNull);
      expect(vehicle.toMap(), isEmpty);
    });

    test('supports label and capacity validation', () {
      expect(
        RiderVehicle(label: List.filled(61, 'x').join()).validate(),
        'Vehicle description must be 60 characters or fewer.',
      );
      expect(
        RiderVehicle(plateNumber: List.filled(13, 'x').join()).validate(),
        'Plate number must be 12 characters or fewer.',
      );
      expect(
        const RiderVehicle(capacityGallons: 101).validate(),
        'Capacity must be between 1 and 100 containers.',
      );
      expect(
        const RiderVehicle(capacityGallons: 0).validate(),
        'Capacity must be between 1 and 100 containers.',
      );
      expect(const RiderVehicle(capacityGallons: 1).validate(), isNull);
      expect(const RiderVehicle(capacityGallons: 100).validate(), isNull);
    });
  });

  test('suggested capacities are guidance only', () {
    expect(RiderVehicle.suggestedCapacity(RiderVehicleType.motorcycle), 4);
    expect(RiderVehicle.suggestedCapacity(RiderVehicleType.tricycle), 12);
    expect(RiderVehicle.suggestedCapacity(RiderVehicleType.bicycle), 2);
    expect(RiderVehicle.suggestedCapacity(RiderVehicleType.van), 30);
    expect(RiderVehicle.suggestedCapacity(RiderVehicleType.other), 5);
    expect(RiderVehicle.suggestedCapacity(null), 5);
    expect(const RiderVehicle(type: RiderVehicleType.motorcycle).toMap(), {
      'vehicleType': 'motorcycle',
    });
  });
}
