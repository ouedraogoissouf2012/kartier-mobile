import 'package:dio/dio.dart';

/// Échanges avec `RevueDemandeController` (kartier-backend, `/api/v1/demandes/{id}/review`). Les
/// corps sont rendus bruts : leur décodage et leur validation reviennent au modèle.
class RevueRemoteDatasource {
  const RevueRemoteDatasource(this._dio);

  final Dio _dio;

  /// Corps de `GET /demandes/{id}/review` : `RevueResponse`.
  Future<Object?> consulter(String demandeId) async => (await _dio.get<Object?>(_chemin(demandeId))).data;

  /// Corps de `POST /demandes/{id}/review` (201) : `RevueResponse` après la note. Le corps envoyé ne
  /// désigne ni l'évaluateur (le jeton) ni l'évalué (l'autre participant, déduit par le serveur).
  Future<Object?> noter(String demandeId, {required int note, String? commentaire}) async => (await _dio.post<Object?>(
        _chemin(demandeId),
        data: {'note': note, if (commentaire != null) 'commentaire': commentaire},
      ))
          .data;

  static String _chemin(String demandeId) => '/demandes/${Uri.encodeComponent(demandeId)}/review';
}
