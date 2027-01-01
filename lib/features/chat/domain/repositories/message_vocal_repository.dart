import 'dart:typed_data';

import '../entities/audio_vocal.dart';
import '../entities/enregistrement_vocal.dart';
import '../entities/message.dart';

/// Messages vocaux du chat (kartier-backend #12 : `POST /messages/audio`, `GET /messages/audio/{id}`).
/// L'auteur et le lecteur sont toujours l'utilisateur du jeton, participant de la conversation.
///
/// Chaque méthode échoue avec une `Failure` typée (`core/error/failures.dart`) : `NetworkFailure` hors
/// ligne, `UnauthorizedFailure` (401), `ForbiddenFailure` (403 : conversation ou message inexistant ou
/// d'autrui), `ServerFailure` pour toute autre erreur ou une réponse incohérente.
abstract class MessageVocalRepository {
  /// Envoie [enregistrement] dans la conversation ; rend le message vocal enregistré, avec la durée
  /// mesurée par le serveur. [progression] reçoit la part déjà envoyée, de 0 à 1.
  ///
  /// Échoue en plus avec une `ValidationFailure` (400 : fichier vide, format refusé, plus de 60 s), une
  /// `PayloadTooLargeFailure` (413 : plus de 2 Mo) ou une `UnsupportedMediaTypeFailure` (415), avec le
  /// motif du serveur s'il en donne un.
  Future<ChatMessage> envoyer({
    required String conversationId,
    required EnregistrementVocal enregistrement,
    void Function(double part)? progression,
  });

  /// Le fichier d'un message vocal, octet pour octet. Échoue en plus avec une `NotFoundFailure` (404 :
  /// le message n'est pas vocal).
  Future<Uint8List> lire(AudioVocal audio);
}
