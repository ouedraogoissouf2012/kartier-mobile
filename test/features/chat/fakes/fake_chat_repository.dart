import 'dart:async';

import 'package:kartier_mobile/features/chat/domain/entities/conversation.dart';
import 'package:kartier_mobile/features/chat/domain/entities/message.dart';
import 'package:kartier_mobile/features/chat/domain/repositories/chat_repository.dart';

ChatMessage messageDeTest(
  String id, {
  String conversationId = 'conv-1',
  String auteurId = 'u-presta-1',
  String contenu = 'Bonjour',
}) =>
    ChatMessage(
      id: id,
      conversationId: conversationId,
      auteurId: auteurId,
      auteurNom: 'Awa Koné',
      contenu: contenu,
      lu: false,
      createdAt: DateTime(2026, 12, 25, 10),
    );

Conversation conversationDeTest(String id) => Conversation(
      id: id,
      clientId: 'u-client-1',
      clientNom: 'Yao Kouassi',
      prestataireId: 'u-presta-1',
      prestataireNom: 'Awa Koné',
      createdAt: DateTime(2026, 12, 24),
    );

/// Double asynchrone d'[ChatRepository].
///
/// Le temps réel est piloté par le test : [recevoir] délivre un message comme le
/// ferait l'abonnement STOMP, et [envoiRetenu] suspend l'envoi REST pour
/// intercaler des événements pendant qu'il est en cours.
class FakeChatRepository implements ChatRepository {
  List<Conversation> conversations = [];
  List<ChatMessage> historique = [];

  Object? erreurConversations;
  Object? erreurHistorique;
  Object? erreurEnvoi;

  /// Si non nul, [sendMessage] attend ce signal avant de répondre.
  Completer<void>? envoiRetenu;

  /// Identifiant attribué par le « serveur » au prochain message envoyé.
  String idProchainMessage = 'm-envoye';

  final List<String> lecturesHistorique = [];
  final List<({String conversationId, String contenu})> envois = [];
  final List<String> abonnementsTempsReel = [];
  int nbDeconnexions = 0;
  void Function(ChatMessage)? _abonne;

  /// Vrai tant qu'un abonnement temps réel est actif.
  bool get abonne => _abonne != null;

  /// Simule un message reçu par WebSocket.
  void recevoir(ChatMessage message) {
    final abonne = _abonne;
    if (abonne == null) throw StateError('Aucun abonnement temps réel actif');
    abonne(message);
  }

  @override
  Future<List<Conversation>> getConversations() async {
    final erreur = erreurConversations;
    if (erreur != null) throw erreur;
    return List.of(conversations);
  }

  @override
  Future<Conversation> openConversation({required String prestataireId, String? demandeId}) async =>
      conversationDeTest('conv-ouverte');

  @override
  Future<List<ChatMessage>> getMessages(String conversationId, {int page = 0}) async {
    lecturesHistorique.add(conversationId);
    final erreur = erreurHistorique;
    if (erreur != null) throw erreur;
    return List.of(historique);
  }

  @override
  Future<ChatMessage> sendMessage({required String conversationId, required String contenu}) async {
    envois.add((conversationId: conversationId, contenu: contenu));
    if (envoiRetenu != null) await envoiRetenu!.future;
    final erreur = erreurEnvoi;
    if (erreur != null) throw erreur;
    return messageDeTest(
      idProchainMessage,
      conversationId: conversationId,
      auteurId: 'u-client-1',
      contenu: contenu,
    );
  }

  @override
  void connectRealtime({
    required String conversationId,
    required void Function(ChatMessage) onMessage,
  }) {
    abonnementsTempsReel.add(conversationId);
    _abonne = onMessage;
  }

  @override
  void disconnect() {
    nbDeconnexions++;
    _abonne = null;
  }
}
