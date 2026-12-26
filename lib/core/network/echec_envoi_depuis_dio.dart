import 'package:dio/dio.dart';

import '../error/echec_envoi.dart';
import 'failure_depuis_dio.dart';

/// Classe l'échec d'une écriture non idempotente selon que le serveur a pu l'enregistrer (#15).
///
/// Fondé sur le code de Dio 5.9 (`io_adapter.dart`) : `connectionError` et `connectionTimeout` ne
/// sont levées que pendant l'ouverture de la connexion (`HttpClient.openUrl`), avant l'envoi du
/// moindre octet ; tout échec plus tardif (envoi du corps, attente de la réponse, connexion coupée,
/// connexion réutilisée fermée par le serveur) arrive en `sendTimeout`, `receiveTimeout` ou
/// `unknown`. Dans le doute, l'échec est classé incertain : un faux « incertain » coûte une
/// question à l'utilisateur, un faux « non parvenu » coûte un doublon.
EchecEnvoi echecEnvoiDepuisDio(DioException erreur) {
  switch (erreur.type) {
    case DioExceptionType.connectionError:
    case DioExceptionType.connectionTimeout:
      return const EnvoiNonParvenu();
    case DioExceptionType.badResponse:
      final statut = erreur.response?.statusCode ?? 0;
      if (statut == 401) return const EnvoiSessionRefusee();
      // 408 : le serveur a renoncé à attendre la requête ; 429 : il l'a rejetée sans la traiter.
      if (statut == 408 || statut == 429) return const EnvoiNonParvenu();
      if (statut >= 400 && statut < 500) return EnvoiRefuse(statut: statut, motif: motifDuServeur(erreur.response));
      // 5xx : l'erreur peut survenir APRÈS l'enregistrement (diffusion temps réel du message, proxy
      // qui abandonne l'attente).
      return const EnvoiIncertain();
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.unknown:
    case DioExceptionType.cancel:
    case DioExceptionType.badCertificate:
      return const EnvoiIncertain();
  }
}
