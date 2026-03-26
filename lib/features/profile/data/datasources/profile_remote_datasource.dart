import 'package:dio/dio.dart';

class ProfileRemoteDatasource {
  final Dio _dio;

  const ProfileRemoteDatasource(this._dio);

  Future<Map<String, dynamic>> getProfile(String userId) async {
    final res = await _dio.get('/users/$userId/profile');
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getMyProfile() async {
    final res = await _dio.get('/users/me');
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateProfile({
    String? nom,
    String? telephone,
    String? photoUrl,
    String? quartierId,
  }) async {
    final res = await _dio.put('/users/me', data: {
      if (nom != null) 'nom': nom,
      if (telephone != null) 'telephone': telephone,
      if (photoUrl != null) 'photoUrl': photoUrl,
      if (quartierId != null) 'quartierId': quartierId,
    });
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getMesStats() async {
    final res = await _dio.get('/users/me/stats');
    return res.data as Map<String, dynamic>;
  }

  Future<void> submitEvaluation({
    required String evalueId,
    required int note,
    String? commentaire,
    String? demandeId,
  }) async {
    await _dio.post('/users/evaluations', data: {
      'evalueId': evalueId,
      'note': note,
      if (commentaire != null) 'commentaire': commentaire,
      if (demandeId != null) 'demandeId': demandeId,
    });
  }
}
