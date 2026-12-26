import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Échanges avec `KycController` (kartier-backend, `/api/v1/prestataires/kyc`). Les corps sont rendus
/// bruts : leur décodage et leur validation reviennent au modèle.
class KycRemoteDatasource {
  const KycRemoteDatasource(this._dio);

  final Dio _dio;

  static const _chemin = '/prestataires/kyc';

  /// Durée maximale de l'envoi du formulaire : au-delà, le réseau est tenu pour coupé
  /// (`DioExceptionType.sendTimeout`) au lieu de laisser l'envoi « en cours » indéfiniment. Une
  /// pièce préparée pèse moins d'un mégaoctet : deux minutes couvrent une connexion EDGE.
  static const delaiEnvoi = Duration(minutes: 2);

  /// Corps de `GET /prestataires/kyc` : `StatutKycResponse`.
  Future<Object?> consulter() async => (await _dio.get<Object?>(_chemin)).data;

  /// Corps de `POST /prestataires/kyc/submit` (200) : `StatutKycResponse` après l'envoi. Le formulaire
  /// ne contient que la partie `document` ; le serveur ignore le nom du fichier et le type annoncé,
  /// et reconnaît le format au contenu. Un formulaire neuf est construit à chaque appel (un
  /// `FormData` ne s'envoie qu'une fois).
  Future<Object?> soumettre({
    required Uint8List octets,
    required String nomFichier,
    required String typeMime,
    ProgressCallback? progression,
  }) async =>
      (await _dio.post<Object?>(
        '$_chemin/submit',
        data: FormData.fromMap({
          'document': MultipartFile.fromBytes(octets, filename: nomFichier, contentType: DioMediaType.parse(typeMime)),
        }),
        options: Options(sendTimeout: delaiEnvoi),
        onSendProgress: progression,
      ))
          .data;
}
