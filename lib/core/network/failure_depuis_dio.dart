import 'package:dio/dio.dart';

import '../error/failures.dart';

/// Traduit une erreur de transport Dio en [Failure] typée, pour que la présentation
/// raisonne sur la nature de l'échec (réseau, ressource absente, refus motivé…) et jamais sur
/// le texte d'une exception.
///
/// Première pierre de #30 : seuls les repositories écrits ou revus depuis l'utilisent
/// (profil prestataire et Trust Score, #7 ; notifications, #8 ; revue d'une demande, #11 ;
/// vérification d'identité, #12). Les autres propagent encore des DioException.
Failure failureDepuisDio(DioException erreur) {
  switch (erreur.type) {
    case DioExceptionType.connectionError:
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
      return const NetworkFailure();
    case DioExceptionType.badResponse:
      final reponse = erreur.response;
      final statut = reponse?.statusCode;
      return switch (statut) {
        400 => ValidationFailure(_motifDuServeur(reponse)),
        401 => const UnauthorizedFailure(),
        403 => const ForbiddenFailure(),
        404 => const NotFoundFailure('Ressource introuvable'),
        409 => ConflictFailure(_motifDuServeur(reponse)),
        413 => PayloadTooLargeFailure(_motifDuServeur(reponse)),
        415 => UnsupportedMediaTypeFailure(_motifDuServeur(reponse)),
        _ => ServerFailure('Réponse HTTP $statut'),
      };
    case DioExceptionType.cancel:
    case DioExceptionType.badCertificate:
    case DioExceptionType.unknown:
      return ServerFailure('Échec de la requête (${erreur.type.name})');
  }
}

/// Le `message` d'un `ErrorResponse` du backend (`{status, message, timestamp}`), rédigé pour
/// l'utilisateur ; `null` si la réponse n'en porte pas de lisible (corps absent, page HTML d'un
/// proxy, message vide). Le corps brut n'est jamais repris.
String? _motifDuServeur(Response<dynamic>? reponse) {
  final corps = reponse?.data;
  if (corps is! Map) return null;
  final message = corps['message'];
  if (message is! String) return null;
  final motif = message.trim();
  return motif.isEmpty ? null : motif;
}
