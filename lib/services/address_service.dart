import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/saved_address.dart';

class AddressException implements Exception {
  const AddressException(this.message);
  final String message;
  @override
  String toString() => message;
}

class AddressService {
  AddressService._();
  static final instance = AddressService._();
  final _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _addresses(String uid) =>
      _db.collection('users').doc(uid).collection('addresses');

  Stream<List<SavedAddress>> streamAddresses(String uid) => _addresses(uid)
      .orderBy('createdAt')
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map(SavedAddress.fromSnapshot)
            .toList(growable: false),
      );

  /// The default address is the customer's delivery address: it is copied
  /// to their profile (users/{uid}) and to the record the owner sees
  /// (customers/{uid}).
  void _setDeliveryAddress(
    WriteBatch batch,
    String uid,
    String address, {
    double? latitude,
    double? longitude,
  }) {
    batch.update(_db.collection('users').doc(uid), {
      'address': address,
      'lat': latitude,
      'lng': longitude,
    });
    batch.set(_db.collection('customers').doc(uid), {
      'address': address,
    }, SetOptions(merge: true));
  }

  /// Saves a new address. The first address, or one saved with
  /// [makeDefault], becomes the delivery address.
  Future<void> add({
    required String uid,
    required String label,
    required String address,
    double? latitude,
    double? longitude,
    bool makeDefault = false,
  }) async {
    if (!_valid(label, address)) {
      throw const AddressException('Enter a label and delivery address.');
    }
    final collection = _addresses(uid);
    final existing = await collection.get();
    if (existing.docs.length >= 5) {
      throw const AddressException('You can save up to 5 addresses.');
    }
    final isDefault = makeDefault || existing.docs.isEmpty;
    final ref = collection.doc();
    final batch = _db.batch();
    if (isDefault) {
      for (final doc in existing.docs) {
        if ((doc.data()['isDefault'] as bool?) ?? false) {
          batch.update(doc.reference, {'isDefault': false});
        }
      }
      _setDeliveryAddress(
        batch,
        uid,
        address.trim(),
        latitude: latitude,
        longitude: longitude,
      );
    }
    batch.set(
      ref,
      SavedAddress(
        id: ref.id,
        label: label,
        address: address.trim(),
        isDefault: isDefault,
        createdAt: DateTime.now(),
        latitude: latitude,
        longitude: longitude,
      ).toJson(),
    );
    await batch.commit();
  }

  /// Saves changes to an address. With [makeDefault], or when it already is
  /// the default, it also becomes the delivery address.
  Future<void> update({
    required String uid,
    required SavedAddress address,
    bool makeDefault = false,
  }) async {
    if (!_valid(address.label, address.address)) {
      throw const AddressException('Enter a label and delivery address.');
    }
    final isDefault = makeDefault || address.isDefault;
    final batch = _db.batch();
    if (isDefault && !address.isDefault) {
      final others = await _addresses(uid).get();
      for (final doc in others.docs) {
        if (doc.id != address.id &&
            ((doc.data()['isDefault'] as bool?) ?? false)) {
          batch.update(doc.reference, {'isDefault': false});
        }
      }
    }
    batch.update(_addresses(uid).doc(address.id), {
      'label': address.label,
      'address': address.address.trim(),
      'latitude': address.latitude,
      'longitude': address.longitude,
      'isDefault': isDefault,
    });
    if (isDefault) {
      _setDeliveryAddress(
        batch,
        uid,
        address.address.trim(),
        latitude: address.latitude,
        longitude: address.longitude,
      );
    }
    await batch.commit();
  }

  Future<void> setDefault(String uid, String addressId) async {
    final snapshot = await _addresses(uid).get();
    final chosen = snapshot.docs.where((doc) => doc.id == addressId);
    if (chosen.isEmpty) {
      throw const AddressException('This address no longer exists.');
    }
    final data = chosen.first.data();
    final batch = _db.batch();
    for (final doc in snapshot.docs) {
      batch.update(doc.reference, {'isDefault': doc.id == addressId});
    }
    _setDeliveryAddress(
      batch,
      uid,
      (data['address'] as String?) ?? '',
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
    );
    await batch.commit();
  }

  Future<void> delete(String uid, String addressId) async {
    final snapshot = await _addresses(uid).get();
    final matches = snapshot.docs.where((doc) => doc.id == addressId);
    if (matches.isEmpty) return;
    final deleting = matches.first;
    final wasDefault = (deleting.data()['isDefault'] as bool?) ?? false;
    final remaining = snapshot.docs
        .where((doc) => doc.id != addressId)
        .toList();
    final batch = _db.batch();
    batch.delete(deleting.reference);
    if (wasDefault && remaining.isNotEmpty) {
      final promoted = remaining.first;
      batch.update(promoted.reference, {'isDefault': true});
      _setDeliveryAddress(
        batch,
        uid,
        (promoted.data()['address'] as String?) ?? '',
        latitude: (promoted.data()['latitude'] as num?)?.toDouble(),
        longitude: (promoted.data()['longitude'] as num?)?.toDouble(),
      );
    } else if (remaining.isEmpty) {
      _setDeliveryAddress(batch, uid, '');
    }
    await batch.commit();
  }

  bool _valid(String label, String address) =>
      ['Home', 'Work', 'Other'].contains(label) && address.trim().isNotEmpty;
}
