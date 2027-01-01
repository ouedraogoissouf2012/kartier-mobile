import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/failure_depuis_dio.dart';
import '../../domain/entities/audio_vocal.dart';
import '../../domain/entities/enregistrement_vocal.dart';
import '../../domain/entities/message.dart';
import '../../domain/repositories/message_vocal_repository.dart';
import '../datasources/message_vocal_remote_datasource.dart';
import '../models/message_model.dart';

class MessageVocalRepositoryImpl implements MessageVocalRepository {
  const MessageVocalRepositoryImpl(this._remote);

  final MessageVocalRemoteDatasource _remote;

  @override
  Future<ChatMessage> envoyer({
    required String conversationId,
    required EnregistrementVocal enregistrement,
    void Function(double part)? progression,
  }) async {
    final corps = await _transporter(() => _remote.envoyer(
          conversationId: conversationId,
          cheminFichier: enregistrement.chemin,
          progression: progression == null ? null : (envoyes, total) => _signaler(progression, envoyes, total),
        ));
    final message = _decoder(corps);
    // Le serveur rend le message vocal qu'il vient d'enregistrer dans cette conversation : tout autre
    // message contredit l'envoi, rien n'est tenu pour envoyé.
    if (!message.estVocal || message.conversationId != conversationId) {
      throw ServerFailure('Envoi du message vocal : réponse incohérente (message ${message.id})');
    }
    return message;
  }

  @override
  Future<Uint8List> lire(AudioVocal audio) async {
    final Uint8List octets;
    try {
      octets = await _transporter(() => _remote.lire(audio.chemin));
    } on FormatException catch (erreur) {
      throw ServerFailure('Message vocal : ${erreur.message}');
    }
    if (octets.isEmpty) throw const ServerFailure('Message vocal : fichier vide');
    return octets;
  }

  /// Part envoyée, de 0 à 1 ; rien tant que la taille totale est inconnue (Dio passe alors -1).
  static void _signaler(void Function(double part) progression, int envoyes, int total) {
    if (total <= 0) return;
    progression((envoyes / total).clamp(0.0, 1.0));
  }

  /// Erreur de transport traduite en [Failure] typée.
  static Future<T> _transporter<T>(Future<T> Function() echange) async {
    try {
      return await echange();
    } on DioException catch (erreur) {
      throw failureDepuisDio(erreur);
    }
  }

  /// Réponse illisible traduite en [ServerFailure] : jamais de message inventé.
  static ChatMessage _decoder(Object? corps) {
    try {
      return MessageModel.depuisCorps(corps).toDomain();
    } on FormatException catch (erreur) {
      throw ServerFailure('Message vocal illisible : ${erreur.message}');
    }
  }
}
