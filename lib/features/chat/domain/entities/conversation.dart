import 'message.dart';

class Conversation {
  final String id;
  final String clientId;
  final String clientNom;
  final String prestataireId;
  final String prestataireNom;
  final String? demandeId;
  final ChatMessage? dernierMessage;

  /// Date de création ; `null` quand le serveur ne la donne pas : c'est le cas de la réponse à la
  /// CRÉATION d'une conversation (backend main 2e83d8a, mesuré en e2e, #21).
  final DateTime? createdAt;

  const Conversation({
    required this.id,
    required this.clientId,
    required this.clientNom,
    required this.prestataireId,
    required this.prestataireNom,
    this.demandeId,
    this.dernierMessage,
    required this.createdAt,
  });

  String interlocuteurNom(String myId) =>
      myId == clientId ? prestataireNom : clientNom;
}
