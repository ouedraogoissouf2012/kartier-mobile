import 'package:dio/dio.dart';

import '../../../../core/error/echec_envoi.dart';
import '../../../../core/network/echec_envoi_depuis_dio.dart';
import '../../domain/entities/message.dart';
import '../../domain/services/expediteur_messages.dart';
import '../datasources/chat_remote_datasource.dart';

/// [ExpediteurMessages] sur `POST /chat/messages` (#15).
class ExpediteurMessagesHttp implements ExpediteurMessages {
  const ExpediteurMessagesHttp(this._remote);

  final ChatRemoteDatasource _remote;

  @override
  Future<ChatMessage> envoyer({required String conversationId, required String contenu}) async {
    try {
      final modele = await _remote.sendMessage(conversationId: conversationId, contenu: contenu);
      return modele.toDomain();
    } on DioException catch (erreur) {
      throw echecEnvoiDepuisDio(erreur);
    } catch (_) {
      // Réponse 2xx au corps illisible : le serveur a créé le message, mais on ne sait pas lequel.
      throw const EnvoiIncertain();
    }
  }
}
