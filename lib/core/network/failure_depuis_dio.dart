import 'package:dio/dio.dart';

import '../error/failures.dart';

/// Traduit une erreur de transport Dio en [Failure] typée, pour que la présentation
/// raisonne sur la nature de l'échec (réseau, ressource absente…) et jamais sur le texte
/// d'une exception.
///
/// Première pierre de #30 : seuls les repositories écrits ou revus depuis l'utilisent
/// (profil prestataire et Trust Score, #7). Les autres propagent encore des DioException.
Failure failureDepuisDio(DioException erreur) {
  switch (erreur.type) {
    case DioExceptionType.connectionError:
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
      return const NetworkFailure();
    case DioExceptionType.badResponse:
      final statut = erreur.response?.statusCode;
      if (statut == 401) return const UnauthorizedFailure();
      if (statut == 404) return const NotFoundFailure('Ressource introuvable');
      return ServerFailure('Réponse HTTP $statut');
    case DioExceptionType.cancel:
    case DioExceptionType.badCertificate:
    case DioExceptionType.unknown:
      return ServerFailure('Échec de la requête (${erreur.type.name})');
  }
}
