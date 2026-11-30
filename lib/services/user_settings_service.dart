import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../data/app_store.dart';
import '../models/rider_vehicle.dart';
import '../models/settings_validators.dart';
import '../models/user_profile.dart';
import '../models/user_role.dart';
import 'auth_service.dart';

class NotificationPreferences {
  const NotificationPreferences({
    this.orderUpdates = true,
    this.promotions = true,
  });
  final bool orderUpdates;
  final bool promotions;

  factory NotificationPreferences.fromJson(Map<String, dynamic>? json) =>
      NotificationPreferences(
        orderUpdates: (json?['orderUpdates'] as bool?) ?? true,
        promotions: (json?['promotions'] as bool?) ?? true,
      );

  Map<String, dynamic> toJson() => {
    'orderUpdates': orderUpdates,
    'promotions': promotions,
  };
}

class UserSettingsException implements Exception {
  const UserSettingsException(this.message);
  final String message;
  @override
  String toString() => message;
}

class UserSettingsService extends ChangeNotifier {
  UserSettingsService._();
  static final instance = UserSettingsService._();

  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _subscription;
  int _generation = 0;
  bool loading = false;

  UserProfile? get profile => AppStore.instance.currentUserProfile;

  Future<void> start(String uid) async {
    final generation = ++_generation;
    final previous = _subscription;
    _subscription = null;
    await previous?.cancel();
    if (generation != _generation) return;
    loading = true;
    notifyListeners();
    _subscription = _db
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen(
          (snapshot) {
            if (generation != _generation) return;
            if (snapshot.exists) {
              AppStore.instance.setCurrentUserProfile(
                UserProfile.fromJson({...snapshot.data()!, 'uid': uid}),
              );
            } else if (AppStore.instance.currentUserProfile?.uid == uid) {
              AppStore.instance.setCurrentUserProfile(null);
            }
            loading = false;
            notifyListeners();
          },
          onError: (_) {
            if (generation != _generation) return;
            loading = false;
            notifyListeners();
          },
        );
  }

  Future<void> stop() async {
    ++_generation;
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
  }

  Future<void> clear() async {
    await stop();
    loading = false;
    await AppStore.instance.stop();
    notifyListeners();
  }

  Future<void> updateProfile({
    required String uid,
    required String name,
    required String phone,
  }) async {
    name = name.trim();
    if (name.isEmpty) {
      throw const UserSettingsException('Enter your full name.');
    }
    if (validatePhone(phone) != null) {
      throw const UserSettingsException(
        'Enter a valid Philippine mobile number.',
      );
    }
    phone = normalizePhone(phone);
    final current = profile;
    final canUpdateName =
        current?.uid != uid || current?.role != UserRole.rider;
    final batch = _db.batch();
    batch.update(_db.collection('users').doc(uid), {
      if (canUpdateName) 'name': name,
      'phone': phone,
    });
    final snap = await _db.collection('users').doc(uid).get();
    final role = snap.data()?['role'];
    if (role == 'customer') {
      batch.update(_db.collection('customers').doc(uid), {
        'name': name,
        'phone': phone,
      });
    }
    await batch.commit();
    if (current?.uid == uid) {
      AppStore.instance.setCurrentUserProfile(
        current!.copyWith(
          name: canUpdateName ? name : current.name,
          phone: phone,
        ),
      );
    }
    notifyListeners();
  }

  bool get hasPasswordProvider =>
      _auth.currentUser?.providerData.any(
        (provider) => provider.providerId == 'password',
      ) ??
      false;

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw const UserSettingsException(
        'Sign in again to change your password.',
      );
    }
    if (newPassword.length < 8) {
      throw const UserSettingsException(
        'Password must be at least 8 characters.',
      );
    }
    try {
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (error) {
      throw AuthException.fromCode(error.code);
    }
  }

  Future<void> updatePreferences(
    String uid,
    NotificationPreferences preferences,
  ) => _db.collection('users').doc(uid).update({
    'preferences': preferences.toJson(),
  });

  Future<void> updatePayment({
    required String uid,
    required String method,
    String? gcashNumber,
  }) async {
    if (method != 'cash' && method != 'gcash') {
      throw const UserSettingsException('Choose a valid payment method.');
    }
    if (method == 'gcash' &&
        (gcashNumber == null || validatePhone(gcashNumber) != null)) {
      throw const UserSettingsException('Enter a valid GCash mobile number.');
    }
    await _db.collection('users').doc(uid).update({
      'defaultPayment': method,
      'gcashNumber': method == 'gcash' ? normalizePhone(gcashNumber!) : null,
    });
  }

  Future<void> updateRiderContact({
    required String uid,
    required String phone,
    required RiderVehicle vehicle,
    String emergencyName = '',
    String emergencyPhone = '',
  }) async {
    if (validatePhone(phone) != null) {
      throw const UserSettingsException('Enter a valid phone number.');
    }
    final hasName = emergencyName.trim().isNotEmpty;
    final hasPhone = emergencyPhone.trim().isNotEmpty;
    if (hasName != hasPhone) {
      throw const UserSettingsException(
        'Enter both emergency contact name and phone.',
      );
    }
    if (hasPhone && validatePhone(emergencyPhone) != null) {
      throw const UserSettingsException(
        'Enter a valid emergency contact mobile number.',
      );
    }
    if (vehicle.type == null) {
      throw const UserSettingsException('Choose a vehicle type.');
    }
    final vehicleError = vehicle.validate(includeCapacity: false);
    if (vehicleError != null) {
      throw UserSettingsException(vehicleError);
    }
    await _db.collection('users').doc(uid).update({
      'phone': normalizePhone(phone),
      'vehicleType': vehicle.type!.value,
      'vehicleLabel': vehicle.label?.trim() ?? '',
      'plateNumber': vehicle.plateNumber?.trim() ?? '',
      'emergencyContactName': emergencyName.trim(),
      'emergencyContactPhone': hasPhone ? normalizePhone(emergencyPhone) : '',
    });
    final current = profile;
    if (current?.uid == uid) {
      AppStore.instance.setCurrentUserProfile(
        current!.copyWith(
          phone: normalizePhone(phone),
          vehicleType: vehicle.type!.value,
          vehicleLabel: vehicle.label?.trim() ?? '',
          plateNumber: vehicle.plateNumber?.trim() ?? '',
          emergencyContactName: emergencyName.trim(),
          emergencyContactPhone: hasPhone ? normalizePhone(emergencyPhone) : '',
        ),
      );
    }
    notifyListeners();
  }

  Future<void> setOnDuty(String uid, bool onDuty) async {
    await _db.collection('users').doc(uid).update({'onDuty': onDuty});
    final current = profile;
    if (current?.uid == uid) {
      AppStore.instance.setCurrentUserProfile(
        current!.copyWith(onDuty: onDuty),
      );
    }
    notifyListeners();
  }
}
