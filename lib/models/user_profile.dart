import 'rider_vehicle.dart';
import 'user_role.dart';

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    required this.address,
    required this.role,
    required this.createdAt,
    this.fcmToken,
    this.lat,
    this.lng,
    this.active = true,
    this.onDuty = false,
    String? vehicle,
    String? vehicleLabel,
    this.vehicleType,
    this.plateNumber,
    this.capacityGallons,
    this.emergencyContactName,
    this.emergencyContactPhone,
    this.defaultPayment = 'cash',
    this.gcashNumber,
    this.preferences,
  }) : vehicleLabel = vehicleLabel ?? vehicle;

  final String uid;
  final String name;
  final String email;
  final String phone;
  final String address;
  final UserRole role;
  final DateTime createdAt;
  final String? fcmToken;
  final double? lat;
  final double? lng;
  final bool active;
  final bool onDuty;
  final String? vehicleType;
  final String? vehicleLabel;
  final String? plateNumber;
  final int? capacityGallons;
  final String? emergencyContactName;
  final String? emergencyContactPhone;
  final String defaultPayment;
  final String? gcashNumber;
  final Map<String, dynamic>? preferences;

  String? get vehicle => vehicleLabel;
  RiderVehicle get riderVehicle => RiderVehicle.fromMap({
    if (vehicleType != null) 'vehicleType': vehicleType,
    if (vehicleLabel != null) 'vehicleLabel': vehicleLabel,
    if (plateNumber != null) 'plateNumber': plateNumber,
    if (capacityGallons != null) 'capacityGallons': capacityGallons,
  });

  String get displayName {
    final fullName = name.trim();
    if (_isPersonName(fullName)) return fullName;

    final atIndex = email.indexOf('@');
    final emailName = atIndex > 0 ? email.substring(0, atIndex).trim() : '';
    return _isPersonName(emailName) ? emailName : 'there';
  }

  String get firstName => displayName.split(RegExp(r'\s+')).first;

  bool _isPersonName(String value) =>
      value.isNotEmpty &&
      !const {'customer', 'owner', 'rider'}.contains(value.toLowerCase());

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'name': name,
    'email': email,
    'phone': phone,
    'address': address,
    'role': role.toJson(),
    'createdAt': createdAt.toIso8601String(),
    if (fcmToken != null) 'fcmToken': fcmToken,
    if (lat != null) 'lat': lat,
    if (lng != null) 'lng': lng,
    'active': active,
    'onDuty': onDuty,
    ...riderVehicle.toMap(),
    if (emergencyContactName != null)
      'emergencyContactName': emergencyContactName,
    if (emergencyContactPhone != null)
      'emergencyContactPhone': emergencyContactPhone,
    'defaultPayment': defaultPayment,
    if (gcashNumber != null) 'gcashNumber': gcashNumber,
    if (preferences != null) 'preferences': preferences,
  };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final riderVehicle = RiderVehicle.fromMap(json);
    return UserProfile(
      uid: (json['uid'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      phone: (json['phone'] as String?) ?? '',
      address: (json['address'] as String?) ?? '',
      role: UserRoleX.fromJson(json['role'] as String?),
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      fcmToken: json['fcmToken'] as String?,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      active: (json['active'] as bool?) ?? true,
      onDuty: (json['onDuty'] as bool?) ?? false,
      vehicleType: riderVehicle.type?.value,
      vehicleLabel: riderVehicle.label,
      plateNumber: riderVehicle.plateNumber,
      capacityGallons: riderVehicle.capacityGallons,
      emergencyContactName: json['emergencyContactName'] as String?,
      emergencyContactPhone: json['emergencyContactPhone'] as String?,
      defaultPayment: (json['defaultPayment'] as String?) ?? 'cash',
      gcashNumber: json['gcashNumber'] as String?,
      preferences: json['preferences'] is Map
          ? Map<String, dynamic>.from(json['preferences'] as Map)
          : null,
    );
  }

  UserProfile copyWith({
    String? uid,
    String? name,
    String? email,
    String? phone,
    String? address,
    UserRole? role,
    DateTime? createdAt,
    String? fcmToken,
    double? lat,
    double? lng,
    bool? active,
    bool? onDuty,
    String? vehicle,
    String? vehicleType,
    String? vehicleLabel,
    String? plateNumber,
    int? capacityGallons,
    String? emergencyContactName,
    String? emergencyContactPhone,
    String? defaultPayment,
    String? gcashNumber,
    Map<String, dynamic>? preferences,
  }) => UserProfile(
    uid: uid ?? this.uid,
    name: name ?? this.name,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    address: address ?? this.address,
    role: role ?? this.role,
    createdAt: createdAt ?? this.createdAt,
    fcmToken: fcmToken ?? this.fcmToken,
    lat: lat ?? this.lat,
    lng: lng ?? this.lng,
    active: active ?? this.active,
    onDuty: onDuty ?? this.onDuty,
    vehicleType: vehicleType ?? this.vehicleType,
    vehicleLabel: vehicleLabel ?? vehicle ?? this.vehicleLabel,
    plateNumber: plateNumber ?? this.plateNumber,
    capacityGallons: capacityGallons ?? this.capacityGallons,
    emergencyContactName: emergencyContactName ?? this.emergencyContactName,
    emergencyContactPhone: emergencyContactPhone ?? this.emergencyContactPhone,
    defaultPayment: defaultPayment ?? this.defaultPayment,
    gcashNumber: gcashNumber ?? this.gcashNumber,
    preferences: preferences ?? this.preferences,
  );
}
