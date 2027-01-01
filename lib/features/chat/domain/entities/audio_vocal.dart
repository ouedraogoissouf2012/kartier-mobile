import 'package:equatable/equatable.dart';

/// L'enregistrement joint à un message vocal (kartier-backend #12, `MessageResponse.audio`), tel que
/// l'application le connaît avant de l'écouter. Le fichier lui-même n'est lisible que par l'API, avec
/// le jeton d'un participant de la conversation.
final class AudioVocal extends Equatable {
  const AudioVocal({required this.duree, required this.typeMime, required this.chemin});

  /// Durée mesurée par le serveur dans le fichier, jamais celle qu'annonce l'auteur.
  final Duration duree;

  /// Type réel du fichier (`audio/mp4`, `audio/ogg`, `audio/mpeg`), reconnu par le serveur à ses octets.
  final String typeMime;

  /// Chemin de l'API qui diffuse le fichier (`/api/v1/messages/audio/{id du message}`), relatif au
  /// serveur : jamais une URL publique.
  final String chemin;

  @override
  List<Object?> get props => [duree, typeMime, chemin];
}
