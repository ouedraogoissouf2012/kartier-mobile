import 'message.dart';

class Conversation {
  final String id;
  final String clientId;
  final String clientNom;
  final String prestataireId;
  final String prestataireNom;
  final String? demandeId;
  final ChatMessage? dernierMessage;
  final DateTime createdAt;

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
