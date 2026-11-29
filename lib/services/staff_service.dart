import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/rider_vehicle.dart';
import '../models/settings_validators.dart';
import '../models/user_profile.dart';

class StaffException implements Exception {
  const StaffException(this.message);
  final String message;
  @override
  String toString() => message;
}

class RiderProfileWriteFailure implements Exception {
  const RiderProfileWriteFailure({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    required this.vehicleDetails,
    required this.message,
  });

  final String uid;
  final String name;
  final String email;
  final String phone;
  final RiderVehicle vehicleDetails;
  final String message;

  @override
  String toString() => message;
}

class StaffService {
  StaffService._();
  static final instance = StaffService._();
  final _db = FirebaseFirestore.instance;

  Stream<List<UserProfile>> riders() => _db
      .collection('users')
      .where('role', isEqualTo: 'rider')
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((doc) => UserProfile.fromJson({...doc.data(), 'uid': doc.id}))
            .toList(growable: false),
      );

  Stream<List<UserProfile>> assignableRiders() => riders().map(
    (profiles) =>
        profiles.where((profile) => profile.active).toList(growable: false),
  );

  Future<String> createRider({
    required String name,
    required String email,
    required String phone,
    RiderVehicle vehicleDetails = const RiderVehicle(),
  }) async {
    name = name.trim();
    email = email.trim().toLowerCase();
    if (name.isEmpty) {
      throw const StaffException('Enter the rider’s name.');
    }
    if (!isValidEmailAddress(email)) {
      throw const StaffException('Enter a valid email address.');
    }
    if (validatePhone(phone) != null) {
      throw const StaffException('Enter a valid Philippine mobile number.');
    }
    final vehicleError = vehicleDetails.validate();
    if (vehicleError != null) throw StaffException(vehicleError);
    if (FirebaseAuth.instance.currentUser?.email?.toLowerCase() == email) {
      throw const StaffException('You cannot add your own account as a rider.');
    }

    final temporaryPassword = _randomPassword();
    FirebaseApp? secondary;
    late final String uid;
    try {
      secondary = await Firebase.initializeApp(
        name: 'rider-setup',
        options: Firebase.app().options,
      );
      final auth = FirebaseAuth.instanceFor(app: secondary);
      final credential = await auth.createUserWithEmailAndPassword(
        email: email,
        password: temporaryPassword,
      );
      uid = credential.user!.uid;
      await auth.signOut();
    } on FirebaseAuthException catch (error) {
      throw StaffException(_friendlyError(error.code));
    } on FirebaseException catch (error) {
      throw StaffException(_friendlyError(error.code));
    } finally {
      if (secondary != null) await secondary.delete();
    }

    await _saveRiderProfile(
      uid: uid,
      name: name,
      email: email,
      phone: phone,
      vehicleDetails: vehicleDetails,
    );
    await resendSetupEmail(email);
    return email;
  }

  Future<String> retryRiderProfileWrite(
    RiderProfileWriteFailure failure,
  ) async {
    await _saveRiderProfile(
      uid: failure.uid,
      name: failure.name,
      email: failure.email,
      phone: failure.phone,
      vehicleDetails: failure.vehicleDetails,
    );
    await resendSetupEmail(failure.email);
    return failure.email;
  }

  Future<void> _saveRiderProfile({
    required String uid,
    required String name,
    required String email,
    required String phone,
    required RiderVehicle vehicleDetails,
  }) async {
    try {
      await _db.collection('users').doc(uid).set({
        'name': name,
        'email': email,
        'phone': normalizePhone(phone),
        'address': '',
        'role': 'rider',
        'active': true,
        'onDuty': false,
        'createdAt': DateTime.now().toIso8601String(),
        ...vehicleDetails.toMap(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (error) {
      throw RiderProfileWriteFailure(
        uid: uid,
        name: name,
        email: email,
        phone: normalizePhone(phone),
        vehicleDetails: vehicleDetails,
        message: _friendlyError(error.code),
      );
    }
  }

  Future<void> updateRiderVehicle(String uid, RiderVehicle vehicle) async {
    if (vehicle.type == null) {
      throw const StaffException('Choose a vehicle type.');
    }
    final validationError = vehicle.validate();
    if (validationError != null) throw StaffException(validationError);
    await _db.collection('users').doc(uid).update(vehicle.toMap());
  }

  Future<void> resendSetupEmail(String email) async {
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: email.trim().toLowerCase(),
      );
    } on FirebaseAuthException catch (error) {
      throw StaffException(_friendlyError(error.code));
    }
  }

  String _randomPassword() {
    const characters =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789!@#\$%&*';
    final random = Random.secure();
    return List.generate(
      20,
      (_) => characters[random.nextInt(characters.length)],
    ).join();
  }

  String _friendlyError(String code) => switch (code) {
    'email-already-in-use' => 'This email already has an account. Ask the person to use a different email, or contact support.',
    'invalid-email' => 'Enter a valid email address.',
    'network-request-failed' =>
      'Network error. Check your connection and try again.',
    'permission-denied' => 'You do not have permission to add a rider. Check the published Firestore rules.',
    _ => 'Could not complete rider setup. Please try again.',
  };

  Future<void> updateRider(
    String uid, {
    required String name,
    required String phone,
  }) async {
    if (name.trim().isEmpty || validatePhone(phone) != null) {
      throw const StaffException('Enter a name and valid mobile number.');
    }
    await _db.collection('users').doc(uid).update({
      'name': name.trim(),
      'phone': normalizePhone(phone),
    });
  }

  Future<void> setActive(String uid, bool active) async {
    if (FirebaseAuth.instance.currentUser?.uid == uid) {
      throw const StaffException('You cannot deactivate your own account.');
    }
    await _db.collection('users').doc(uid).update({'active': active});
  }
}
