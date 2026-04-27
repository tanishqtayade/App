import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/scheme.dart';

class SchemeApiService {
  SchemeApiService._internal();

  static final SchemeApiService _instance = SchemeApiService._internal();

  factory SchemeApiService() => _instance;

  Future<List<Map<String, dynamic>>> getRecommendedSchemes({
    String? gender,
    String? category,
    String? occupation,
    String? income,
  }) {
    return fetchSchemes(<String, dynamic>{
      if (gender != null) 'gender': gender,
      if (category != null) 'category': category,
      if (occupation != null) 'occupation': occupation,
      if (income != null) 'income': income,
    });
  }

  Future<List<Map<String, dynamic>>> fetchSchemes(
    Map<String, dynamic> userProfile,
  ) async {
    try {
      final QuerySnapshot<Map<String, dynamic>> snapshot = await FirebaseFirestore
          .instance
          .collection('schemes')
          .get();

      return snapshot.docs
          .map((QueryDocumentSnapshot<Map<String, dynamic>> doc) {
            final Map<String, dynamic> rawData = doc.data();
            return <String, dynamic>{
              'id': doc.id,
              ...rawData,
              ...Scheme.fromFirestore(doc).toMap(),
            };
          })
          .toList(growable: false);
    } catch (error, stackTrace) {
      print('[scheme_api_service] Failed to fetch schemes from Firestore: $error');
      print(stackTrace);
      return <Map<String, dynamic>>[];
    }
  }
}
