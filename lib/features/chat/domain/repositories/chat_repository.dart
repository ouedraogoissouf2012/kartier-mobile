import '../../../../core/hors_ligne/lecture.dart';
import '../entities/conversation.dart';
import '../entities/etat_file_envois.dart';
import '../entities/message.dart';

abstract class ChatRepository {
  /// Mes conversations. Serveur indisponible : la dernière copie enregistrée sur l'appareil, avec
  /// sa date (#15) ; sans copie, l'échec (`Failure`).
  Future<Lecture<List<Conversation>>> getConversations();

  Future<Conversation> openConversation({
    required String prestataireId,
    String? demandeId,
  });

  /// Historique de [conversationId]. Serveur indisponible : la dernière copie enregistrée, avec sa
  /// date (#15) ; sans copie, l'échec (`Failure`).
  Future<Lecture<List<ChatMessage>>> getMessages(String conversationId, {int page = 0});

  /// Dépose un message texte dans la file d'envoi (#15) : gardé chiffré sur l'appareil, il part
  /// dès que le réseau le permet, sans doublon (voir `RelaisEnvois`). [dejaVus] : mes messages de
  /// même texte déjà affichés dans la conversation.
  Future<void> sendMessage({
    required String conversationId,
    required String contenu,
    Set<String> dejaVus = const {},
  });

  /// La file d'envoi de [conversationId] : son état courant, puis chacune de ses modifications.
  Stream<EtatFileEnvois> suivreEnvois(String conversationId);

  /// Messages de [conversationId] livrés par la file, tels que le serveur les a enregistrés.
  Stream<ChatMessage> messagesLivres(String conversationId);

  /// Renvoie un envoi non confirmé (l'utilisateur accepte le risque de doublon).
  Future<void> renvoyer(String idLocal);

  /// Abandonne un envoi de la file (sauf pendant son envoi).
  Future<void> abandonnerEnvoi(String idLocal);

  /// Oublie les envois non confirmés dont la conversation relue prouve la livraison.
  Future<void> confirmerEnvois(Set<String> idsLocaux);

  void connectRealtime({
    required String conversationId,
    required void Function(ChatMessage) onMessage,
  });
  void disconnect();
}
