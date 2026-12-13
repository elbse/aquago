import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Largest QR image the owner can upload. Stored as base64 in one Firestore
/// document (1 MiB limit), so 600 KB of image becomes about 800 KB.
const kMaxGcashQrBytes = 600 * 1024;

/// The station's GCash details that customers pay to.
class GcashSettings {
  const GcashSettings({
    this.accountName = '',
    this.accountNumber = '',
    this.qrImage,
  });

  final String accountName;
  final String accountNumber;
  final Uint8List? qrImage;

  /// Customers can pay by GCash only once the owner has uploaded a QR code.
  bool get isReady => qrImage != null && qrImage!.isNotEmpty;

  factory GcashSettings.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const GcashSettings();
    Uint8List? image;
    final encoded = json['qrData'];
    if (encoded is String && encoded.isNotEmpty) {
      try {
        image = base64Decode(encoded);
      } on FormatException {
        image = null;
      }
    }
    return GcashSettings(
      accountName: (json['accountName'] as String?) ?? '',
      accountNumber: (json['accountNumber'] as String?) ?? '',
      qrImage: image,
    );
  }
}

class GcashSettingsService extends ChangeNotifier {
  GcashSettingsService._();
  static final instance = GcashSettingsService._();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  DocumentReference<Map<String, dynamic>> get _doc =>
      _db.doc('settings/gcash');
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _subscription;

  GcashSettings settings = const GcashSettings();
  bool loading = true;
  Object? error;

  void start() {
    if (_subscription != null) return;
    loading = true;
    _subscription = _doc.snapshots().listen(
      (snapshot) {
        settings = GcashSettings.fromJson(snapshot.data());
        loading = false;
        error = null;
        notifyListeners();
      },
      onError: (Object value) {
        error = value;
        loading = false;
        notifyListeners();
      },
    );
  }

  void stop() {
    _subscription?.cancel();
    _subscription = null;
    settings = const GcashSettings();
    loading = true;
  }

  /// Owner only. Pass [qrImage] to replace the QR code; leave it null to
  /// keep the current one.
  Future<void> save({
    required String accountName,
    required String accountNumber,
    Uint8List? qrImage,
  }) async {
    if (qrImage != null && qrImage.lengthInBytes > kMaxGcashQrBytes) {
      throw StateError('The QR image is too large. Use a smaller screenshot.');
    }
    await _doc.set({
      'accountName': accountName.trim(),
      'accountNumber': accountNumber.trim(),
      if (qrImage != null) 'qrData': base64Encode(qrImage),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
