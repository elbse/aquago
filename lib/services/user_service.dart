import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_profile.dart';
import '../models/user_role.dart';

/// Manages the `users/{uid}` Firestore documents.
class UserService {
  UserService._();
  static final UserService instance = UserService._();

  final _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  /// Creates (or overwrites) the user's profile document.
  Future<void> createUserProfile({
    required String uid,
    required String name,
    required String email,
    required String phone,
    required String address,
    required UserRole role,
  }) async {
    final profile = UserProfile(
      uid: uid,
      name: name,
      email: email,
      phone: phone,
      address: address,
      role: role,
      createdAt: DateTime.now(),
    );
    final batch = _db.batch();
    batch.set(_users.doc(uid), profile.toJson());
    if (role == UserRole.customer) {
      batch.set(_db.collection('customers').doc(uid), {
        'name': name,
        'phone': phone,
        'address': address,
        'orders': 0,
        'balance': 0,
        'gallons': 0,
        'heldContainers': 0,
        'ownContainers': 0,
      });
    }
    await batch.commit();
  }

  /// Fetches a user's profile from Firestore. Returns null if not found.
  Future<UserProfile?> getUserProfile(String uid) async {
    final snap = await _users.doc(uid).get();
    if (!snap.exists || snap.data() == null) return null;
    return UserProfile.fromJson(snap.data()!..['uid'] = uid);
  }

  /// Returns existing user profiles that have the rider role.
  Future<List<UserProfile>> getRiders() async {
    final snapshot = await _users.where('role', isEqualTo: 'rider').get();
    return snapshot.docs
        .map(
          (document) =>
              UserProfile.fromJson({...document.data(), 'uid': document.id}),
        )
        .toList(growable: false);
  }

  /// Updates the FCM token on the user profile.
  Future<void> updateFcmToken(String uid, String token) async {
    await _users.doc(uid).update({'fcmToken': token});
  }

  /// Updates the user's default address and coordinates.
  Future<void> updateAddress(
    String uid,
    String address, {
    double? lat,
    double? lng,
  }) async {
    await _users.doc(uid).update({
      'address': address,
      'lat': ?lat,
      'lng': ?lng,
    });
  }

  /// Saves contact information in both the user and customer documents.
  Future<void> updateCustomerContact({
    required String uid,
    required String name,
    required String phone,
    required String address,
  }) async {
    final batch = _db.batch();
    batch.set(_users.doc(uid), {
      'name': name,
      'phone': phone,
      'address': address,
    }, SetOptions(merge: true));
    batch.set(_db.collection('customers').doc(uid), {
      'name': name,
      'phone': phone,
      'address': address,
    }, SetOptions(merge: true));
    await batch.commit();
  }

  /// Streams real-time profile changes for the given uid.
  Stream<UserProfile?> streamUserProfile(String uid) {
    return _users.doc(uid).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return UserProfile.fromJson(snap.data()!..['uid'] = uid);
    });
  }
}
