import 'package:cloud_firestore/cloud_firestore.dart';

class SavedAddress {
  const SavedAddress({
    required this.id,
    required this.label,
    required this.address,
    required this.isDefault,
    required this.createdAt,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String label;
  final String address;
  final bool isDefault;
  final DateTime createdAt;
  final double? latitude;
  final double? longitude;

  Map<String, dynamic> toJson() => {
    'label': label,
    'address': address,
    'isDefault': isDefault,
    'createdAt': Timestamp.fromDate(createdAt),
    'latitude': latitude,
    'longitude': longitude,
  };

  factory SavedAddress.fromSnapshot(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? {};
    final createdAt = data['createdAt'];
    return SavedAddress(
      id: snapshot.id,
      label: (data['label'] as String?) ?? 'Other',
      address: (data['address'] as String?) ?? '',
      isDefault: (data['isDefault'] as bool?) ?? false,
      createdAt: createdAt is Timestamp
          ? createdAt.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0),
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
    );
  }
}
