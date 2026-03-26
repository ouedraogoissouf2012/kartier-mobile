class ChatMessage {
  final String id;
  final String conversationId;
  final String auteurId;
  final String auteurNom;
  final String contenu;
  final bool lu;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.auteurId,
    required this.auteurNom,
    required this.contenu,
    required this.lu,
    required this.createdAt,
  });

  bool isFrom(String userId) => auteurId == userId;
}
