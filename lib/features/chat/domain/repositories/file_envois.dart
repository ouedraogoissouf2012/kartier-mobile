import '../entities/envoi_message.dart';

/// Persistance de la file d'envoi des messages (#15), chiffrée au repos.
abstract interface class FileEnvois {
  /// Tous les envois enregistrés, dans l'ordre de dépôt. Une entrée illisible est écartée.
  Future<List<EnvoiMessage>> charger();

  /// Ajoute ou remplace l'envoi [EnvoiMessage.idLocal].
  Future<void> enregistrer(EnvoiMessage envoi);

  Future<void> retirer(String idLocal);
}
