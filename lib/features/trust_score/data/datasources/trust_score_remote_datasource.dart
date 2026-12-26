import 'package:dio/dio.dart';

class TrustScoreRemoteDatasource {
  final Dio _dio;

  const TrustScoreRemoteDatasource(this._dio);

  /// Corps brut de `GET /prestataires/{id}/trust-score` (`TrustScoreResponse`) : son décodage
  /// et sa validation reviennent au modèle.
  Future<Object?> getTrustScore(String prestataireId) async {
    final reponse = await _dio.get<Object?>(
      '/prestataires/${Uri.encodeComponent(prestataireId)}/trust-score',
    );
    return reponse.data;
  }
}
