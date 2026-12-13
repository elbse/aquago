import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/product.dart';
import '../models/station_settings.dart';

class StationSettingsService extends ChangeNotifier {
  StationSettingsService._();
  static final instance = StationSettingsService._();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _subscription;
  StationSettings settings = StationSettings.safeDefaults();
  bool loading = true;
  Object? error;

  void start() {
    if (_subscription != null) return;
    loading = true;
    notifyListeners();
    _subscription = _db
        .doc('settings/station')
        .snapshots()
        .listen(
          (snapshot) {
            settings = StationSettings.fromJson(snapshot.data());
            ProductCatalog.update(settings.catalog);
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
  }

  Future<void> save(StationSettings value) async {
    await _db
        .doc('settings/station')
        .set(value.toJson(), SetOptions(merge: true));
  }

  Stream<StationSettings> snapshots() => _db
      .doc('settings/station')
      .snapshots()
      .map((snapshot) => StationSettings.fromJson(snapshot.data()));

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
