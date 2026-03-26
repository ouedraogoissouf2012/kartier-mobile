import '../../domain/entities/message.dart';

class MessageModel {
  final String id;
  final String conversationId;
  final String auteurId;
  final String auteurNom;
  final String contenu;
  final bool lu;
  final String createdAt;

  const MessageModel({
    required this.id,
    required this.conversationId,
    required this.auteurId,
    required this.auteurNom,
    required this.contenu,
    required this.lu,
    required this.createdAt,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) => MessageModel(
    id: json['id'] as String,
    conversationId: json['conversationId'] as String,
    auteurId: json['auteurId'] as String,
    auteurNom: json['auteurNom'] as String? ?? '',
    contenu: json['contenu'] as String,
    lu: json['lu'] as bool? ?? false,
    createdAt: json['createdAt'] as String? ?? DateTime.now().toIso8601String(),
  );

  ChatMessage toDomain() => ChatMessage(
    id: id,
    conversationId: conversationId,
    auteurId: auteurId,
    auteurNom: auteurNom,
    contenu: contenu,
    lu: lu,
    createdAt: DateTime.parse(createdAt),
  );
}
