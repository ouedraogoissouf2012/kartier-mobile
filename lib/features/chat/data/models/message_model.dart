import '../../domain/entities/audio_vocal.dart';
import '../../domain/entities/message.dart';

/// `MessageResponse` du backend, en REST (historique, envoi, dernier message d'une conversation) comme
/// en STOMP (`/topic/conversation.{id}`).
class MessageModel {
  final String id;
  final String conversationId;
  final String auteurId;
  final String auteurNom;
  final String contenu;
  final bool lu;
  final String createdAt;

  /// L'enregistrement d'un message vocal (`type: AUDIO`, kartier-backend #12), s'il est cohérent.
  final AudioVocal? audio;

  const MessageModel({
    required this.id,
    required this.conversationId,
    required this.auteurId,
    required this.auteurNom,
    required this.contenu,
    required this.lu,
    required this.createdAt,
    this.audio,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) => MessageModel(
    id: json['id'] as String,
    conversationId: json['conversationId'] as String,
    auteurId: json['auteurId'] as String,
    auteurNom: json['auteurNom'] as String? ?? '',
    contenu: json['contenu'] as String,
    lu: json['lu'] as bool? ?? false,
    createdAt: json['createdAt'] as String? ?? DateTime.now().toIso8601String(),
    audio: json['type'] == 'AUDIO' ? _audioDepuisJson(json['audio']) : null,
  );

  /// Corps d'une réponse dont la forme n'est pas garantie : lève une [FormatException] qui nomme le
  /// premier champ obligatoire absent ou mal typé, au lieu d'une erreur de transtypage.
  static MessageModel depuisCorps(Object? corps) {
    if (corps is! Map<String, dynamic>) throw const FormatException('message attendu');
    for (final champ in const ['id', 'conversationId', 'auteurId', 'contenu']) {
      if (corps[champ] is! String) throw FormatException('champ « $champ » absent ou invalide');
    }
    return MessageModel.fromJson(corps);
  }

  /// La partie `audio` d'un message vocal, ou `null` si elle est incohérente : le message s'affiche alors
  /// avec son texte de repli (`contenu`, « Message vocal (0:12) »), que le serveur prévoit pour les
  /// clients qui ne lisent pas les messages vocaux. Le chemin d'écoute doit être un chemin du serveur
  /// (`/…`), jamais une URL vers un autre hôte : le jeton du participant l'accompagne.
  static AudioVocal? _audioDepuisJson(Object? audio) {
    if (audio is! Map) return null;
    final dureeMs = audio['dureeMs'];
    final typeMime = audio['typeMime'];
    final chemin = audio['url'];
    if (dureeMs is! int || dureeMs <= 0) return null;
    if (typeMime is! String || typeMime.trim().isEmpty) return null;
    if (chemin is! String || !chemin.startsWith('/') || chemin.startsWith('//')) return null;
    return AudioVocal(duree: Duration(milliseconds: dureeMs), typeMime: typeMime, chemin: chemin);
  }

  ChatMessage toDomain() => ChatMessage(
    id: id,
    conversationId: conversationId,
    auteurId: auteurId,
    auteurNom: auteurNom,
    contenu: contenu,
    lu: lu,
    createdAt: DateTime.parse(createdAt),
    audio: audio,
  );
}
