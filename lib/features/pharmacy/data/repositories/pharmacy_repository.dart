import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/pharmacy.dart';
import 'package:flutter/foundation.dart';

class PharmacyRepository {
  final FirebaseFirestore _firestore;

  PharmacyRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Pharmacies limitées au [country] et à la [region] de l'utilisateur
  Stream<List<Pharmacy>> watchPharmacies({
    required String country,
    required String region,
  }) {
    try {
      return _firestore
          .collection('pharmacies')
          .where('country', isEqualTo: country)
          .where('region', isEqualTo: region)
          .snapshots(includeMetadataChanges: true)
          .map((snapshot) {
            if (snapshot.docs.isEmpty) {
              return <Pharmacy>[];
            }
            return snapshot.docs
                .map((doc) => Pharmacy.fromMap(doc.data(), doc.id))
                .toList();
          })
          .handleError((error) {
            debugPrint('Firestore pharmacies error: $error');
            return <Pharmacy>[];
          });
    } catch (e) {
      debugPrint('Firestore pharmacies catch: $e');
      return Stream.value(<Pharmacy>[]);
    }
  }

  Future<List<Pharmacy>> getPharmacies() async {
    try {
      final snapshot = await _firestore
          .collection('pharmacies')
          .get(const GetOptions(source: Source.serverAndCache));

      if (snapshot.docs.isEmpty) {
        return <Pharmacy>[];
      }

      return snapshot.docs
          .map((doc) => Pharmacy.fromMap(doc.data(), doc.id))
          .toList();
    } catch (_) {
      return <Pharmacy>[];
    }
  }
}
