// Corps calqués sur les réponses du backend (kartier-backend main 5390aa3) :
// `MessageResponse` (id, conversationId, auteurId, auteurNom, contenu, lu, createdAt, type, audio) et
// `AudioResponse` (dureeMs, format, typeMime, url), tels que les montre `ChatControllerTest` et
// `MessageVocalControllerTest`. Jackson écrit les nulls (`"audio": null` pour un texte).

const _typesMime = {'M4A': 'audio/mp4', 'OGG': 'audio/ogg', 'MP3': 'audio/mpeg'};

/// Un message texte (`type: TEXT`, `audio: null`).
Map<String, dynamic> messageTexteBackend(
  String id, {
  String conversationId = 'conv-1',
  String auteurId = 'u-presta-1',
  String contenu = 'Bonjour',
}) =>
    {
      'id': id,
      'conversationId': conversationId,
      'auteurId': auteurId,
      'auteurNom': 'Awa Koné',
      'contenu': contenu,
      'lu': false,
      'createdAt': '2026-12-25T10:15:30.123456',
      'type': 'TEXT',
      'audio': null,
    };

/// Un message vocal : `contenu` porte le texte de repli du serveur (« Message vocal (m:ss) », en
/// secondes entières, au moins 1 s), `audio.url` le chemin d'écoute relatif de l'API.
Map<String, dynamic> messageVocalBackend(
  String id, {
  String conversationId = 'conv-1',
  String auteurId = 'u-presta-1',
  int dureeMs = 12340,
  String format = 'M4A',
}) {
  final secondes = (dureeMs ~/ 1000) < 1 ? 1 : dureeMs ~/ 1000;
  final repli = 'Message vocal (${secondes ~/ 60}:${(secondes % 60).toString().padLeft(2, '0')})';
  return {
    'id': id,
    'conversationId': conversationId,
    'auteurId': auteurId,
    'auteurNom': 'Awa Koné',
    'contenu': repli,
    'lu': false,
    'createdAt': '2026-12-25T10:15:30.123456',
    'type': 'AUDIO',
    'audio': {
      'dureeMs': dureeMs,
      'format': format,
      'typeMime': _typesMime[format],
      'url': '/api/v1/messages/audio/$id',
    },
  };
}

/// `ErrorResponse` du backend : `{status, message, timestamp}`.
Map<String, dynamic> erreurBackend(int statut, String message) => {
      'status': statut,
      'message': message,
      'timestamp': '2026-12-25T10:15:30.123456',
    };
