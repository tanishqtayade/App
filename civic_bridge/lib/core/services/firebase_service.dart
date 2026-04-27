import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/scheme.dart';

class FirebaseService {
  FirebaseService._internal();

  static final FirebaseService _instance = FirebaseService._internal();

  factory FirebaseService() => _instance;

  CollectionReference<Map<String, dynamic>> get _schemesCollection =>
      FirebaseFirestore.instance.collection('schemes');

  Future<List<Scheme>> fetchSchemes() async {
    try {
      final QuerySnapshot<Map<String, dynamic>> snapshot = await _schemesCollection
          .orderBy('name')
          .get();

      if (snapshot.docs.isEmpty) {
        return governmentSchemes;
      }

      return snapshot.docs
          .map((QueryDocumentSnapshot<Map<String, dynamic>> doc) {
            return Scheme.fromMap(<String, dynamic>{
              'id': doc.id,
              ...doc.data(),
            });
          })
          .toList(growable: false);
    } catch (_) {
      return governmentSchemes;
    }
  }

  Stream<List<Scheme>> watchSchemes() {
    return _schemesCollection.orderBy('name').snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> snapshot) {
        if (snapshot.docs.isEmpty) {
          return governmentSchemes;
        }

        return snapshot.docs
            .map((QueryDocumentSnapshot<Map<String, dynamic>> doc) {
              return Scheme.fromMap(<String, dynamic>{
                'id': doc.id,
                ...doc.data(),
              });
            })
            .toList(growable: false);
      },
    );
  }

  Future<void> migrateLocalSchemesToFirestore({
    Iterable<Scheme>? schemes,
  }) async {
    final List<Scheme> localSchemes = (schemes ?? governmentSchemes).toList();

    final WriteBatch batch = FirebaseFirestore.instance.batch();
    for (final Scheme scheme in localSchemes) {
      final String docId = scheme.id?.trim().isNotEmpty == true
          ? scheme.id!.trim()
          : scheme.name
              .trim()
              .toLowerCase()
              .replaceAll(RegExp(r'[^a-z0-9]+'), '_');

      batch.set(
        _schemesCollection.doc(docId),
        scheme.toMap(),
        SetOptions(merge: true),
      );
    }

    await batch.commit();
  }
}