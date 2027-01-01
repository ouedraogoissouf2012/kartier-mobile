import 'package:dio/dio.dart';

class ProfileRemoteDatasource {
  final Dio _dio;

  const ProfileRemoteDatasource(this._dio);

  Future<Map<String, dynamic>> getProfile(String userId) async {
    final res = await _dio.get('/users/$userId/profile');
    return res.data as Map<String, dynamic>;
  }

  /// Corps JSON de mon profil, tel que reçu : le dépôt le garde en copie locale avant de le
  /// décoder (#15).
  Future<Object?> getMyProfile() async {
    final res = await _dio.get('/users/me');
    return res.data;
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

  /// Corps JSON de mes statistiques, tel que reçu (#15).
  Future<Object?> getMesStats() async {
    final res = await _dio.get('/users/me/stats');
    return res.data;
  }
}
