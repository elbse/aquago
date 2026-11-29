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

  Future<void> add({
    required String uid,
    required String label,
    required String address,
  }) async {
    if (!_valid(label, address)) {
      throw const AddressException('Enter a label and delivery address.');
    }
    final collection = _addresses(uid);
    final count = await collection.count().get();
    if ((count.count ?? 0) >= 5) {
      throw const AddressException('You can save up to 5 addresses.');
    }
    final existing = await collection.limit(1).get();
    final makeDefault = existing.docs.isEmpty;
    final ref = collection.doc();
    final batch = _db.batch();
    batch.set(
      ref,
      SavedAddress(
        id: ref.id,
        label: label,
        address: address.trim(),
        isDefault: makeDefault,
        createdAt: DateTime.now(),
      ).toJson(),
    );
    if (makeDefault) {
      batch.update(_db.collection('users').doc(uid), {
        'address': address.trim(),
        'lat': null,
        'lng': null,
      });
    }
    await batch.commit();
  }

  Future<void> update({
    required String uid,
    required SavedAddress address,
  }) async {
    if (!_valid(address.label, address.address)) {
      throw const AddressException('Enter a label and delivery address.');
    }
    final batch = _db.batch();
    batch.update(_addresses(uid).doc(address.id), {
      'label': address.label,
      'address': address.address.trim(),
    });
    if (address.isDefault) {
      batch.update(_db.collection('users').doc(uid), {
        'address': address.address.trim(),
      });
    }
    await batch.commit();
  }

  Future<void> setDefault(String uid, String addressId) async {
    final snapshot = await _addresses(uid).get();
    final batch = _db.batch();
    String defaultAddress = '';
    for (final doc in snapshot.docs) {
      final isDefault = doc.id == addressId;
      batch.update(doc.reference, {'isDefault': isDefault});
      if (isDefault) {
        defaultAddress = (doc.data()['address'] as String?) ?? '';
      }
    }
    batch.update(_db.collection('users').doc(uid), {'address': defaultAddress});
    await batch.commit();
  }

  Future<void> delete(String uid, String addressId) async {
    final snapshot = await _addresses(uid).get();
    if (snapshot.docs.isEmpty) {
      return;
    }
    final deleting = snapshot.docs.firstWhere((doc) => doc.id == addressId);
    final wasDefault = (deleting.data()['isDefault'] as bool?) ?? false;
    final remaining = snapshot.docs
        .where((doc) => doc.id != addressId)
        .toList();
    final batch = _db.batch();
    batch.delete(deleting.reference);
    if (wasDefault && remaining.isNotEmpty) {
      final promoted = remaining.first;
      batch.update(promoted.reference, {'isDefault': true});
      batch.update(_db.collection('users').doc(uid), {
        'address': (promoted.data()['address'] as String?) ?? '',
      });
    } else if (remaining.isEmpty) {
      batch.update(_db.collection('users').doc(uid), {'address': ''});
    }
    await batch.commit();
  }

  bool _valid(String label, String address) =>
      ['Home', 'Work', 'Other'].contains(label) && address.trim().isNotEmpty;
}
