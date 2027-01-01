import 'audio_vocal.dart';

class ChatMessage {
  final String id;
  final String conversationId;
  final String auteurId;
  final String auteurNom;

  /// Texte du message. Pour un message vocal : le texte de repli du serveur (« Message vocal (0:12) »).
  final String contenu;
  final bool lu;
  final DateTime createdAt;

  /// L'enregistrement d'un message vocal (#13) ; `null` pour un message texte.
  final AudioVocal? audio;

  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.auteurId,
    required this.auteurNom,
    required this.contenu,
    required this.lu,
    required this.createdAt,
    this.audio,
  });

  bool isFrom(String userId) => auteurId == userId;

  bool get estVocal => audio != null;
}
