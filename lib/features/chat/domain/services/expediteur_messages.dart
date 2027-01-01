import '../entities/message.dart';

/// Envoie un message texte au serveur (une seule tentative) pour la file d'envoi (#15).
abstract interface class ExpediteurMessages {
  /// Le message tel que le serveur l'a enregistré. Lève une `EchecEnvoi` (core/error) qui dit si le
  /// serveur a pu l'enregistrer malgré l'échec.
  Future<ChatMessage> envoyer({required String conversationId, required String contenu});
}
