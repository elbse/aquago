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
  });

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
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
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
      );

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
  }) =>
      UserProfile(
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
      );
}
