import 'dart:async';

import 'package:kartier_mobile/core/hors_ligne/lecture.dart';
import 'package:kartier_mobile/features/chat/domain/entities/conversation.dart';
import 'package:kartier_mobile/features/chat/domain/entities/envoi_message.dart';
import 'package:kartier_mobile/features/chat/domain/entities/etat_file_envois.dart';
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
/// ferait l'abonnement STOMP. La file d'envoi (#15) aussi : [sendMessage] enregistre le dépôt
/// (et attend [envoiRetenu] s'il est donné) ; [publierFile] et [livrer] simulent ce que la file
/// annonce.
class FakeChatRepository implements ChatRepository {
  List<Conversation> conversations = [];
  List<ChatMessage> historique = [];

  /// Provenance des lectures (copie locale hors ligne, #15).
  Provenance provenanceConversations = const DuServeur();
  Provenance provenanceHistorique = const DuServeur();

  Object? erreurConversations;
  Object? erreurHistorique;

  /// Erreur levée par le dépôt d'un message dans la file.
  Object? erreurEnvoi;

  /// Si non nul, [sendMessage] attend ce signal avant de rendre la main (dépôt en cours).
  Completer<void>? envoiRetenu;

  final List<String> lecturesHistorique = [];
  int nbLecturesConversations = 0;

  /// Messages déposés dans la file d'envoi.
  final List<({String conversationId, String contenu})> envois = [];
  final List<Set<String>> dejaVusDesDepots = [];
  final List<String> renvois = [];
  final List<String> abandons = [];
  final List<Set<String>> confirmations = [];
  final List<String> abonnementsTempsReel = [];
  int nbDeconnexions = 0;
  void Function(ChatMessage)? _abonne;

  final StreamController<void> _changementsFile = StreamController<void>.broadcast(sync: true);
  final StreamController<ChatMessage> _livres = StreamController<ChatMessage>.broadcast();
  EtatFileEnvois _file = const EtatFileEnvois(envois: [], reseauIndisponible: false);

  /// Vrai tant qu'un abonnement temps réel est actif.
  bool get abonne => _abonne != null;

  /// Abonnés à la file d'envoi.
  bool get fileSuivie => _changementsFile.hasListener;

  /// Simule un message reçu par WebSocket.
  void recevoir(ChatMessage message) {
    final abonne = _abonne;
    if (abonne == null) throw StateError('Aucun abonnement temps réel actif');
    abonne(message);
  }

  /// Simule un nouvel état de la file d'envoi (dépôt, essai, échec…).
  void publierFile(List<EnvoiMessage> envois, {bool reseauIndisponible = false}) {
    _file = EtatFileEnvois(envois: envois, reseauIndisponible: reseauIndisponible);
    _changementsFile.add(null);
  }

  /// Simule un message livré par la file (réponse du serveur à l'envoi).
  void livrer(ChatMessage message) => _livres.add(message);

  @override
  Future<Lecture<List<Conversation>>> getConversations() async {
    nbLecturesConversations++;
    final erreur = erreurConversations;
    if (erreur != null) throw erreur;
    return Lecture(List.of(conversations), provenanceConversations);
  }

  @override
  Future<Conversation> openConversation({required String prestataireId, String? demandeId}) async =>
      conversationDeTest('conv-ouverte');

  @override
  Future<Lecture<List<ChatMessage>>> getMessages(String conversationId, {int page = 0}) async {
    lecturesHistorique.add(conversationId);
    final erreur = erreurHistorique;
    if (erreur != null) throw erreur;
    return Lecture(List.of(historique), provenanceHistorique);
  }

  @override
  Future<void> sendMessage({
    required String conversationId,
    required String contenu,
    Set<String> dejaVus = const {},
  }) async {
    envois.add((conversationId: conversationId, contenu: contenu));
    dejaVusDesDepots.add(dejaVus);
    if (envoiRetenu != null) await envoiRetenu!.future;
    final erreur = erreurEnvoi;
    if (erreur != null) throw erreur;
  }

  @override
  Stream<EtatFileEnvois> suivreEnvois(String conversationId) {
    StreamSubscription<void>? abonnement;
    late final StreamController<EtatFileEnvois> sortie;
    EtatFileEnvois deLaConversation() => EtatFileEnvois(
          envois: [for (final e in _file.envois) if (e.conversationId == conversationId) e],
          reseauIndisponible: _file.reseauIndisponible,
        );
    sortie = StreamController<EtatFileEnvois>(
      onListen: () {
        sortie.add(deLaConversation());
        abonnement = _changementsFile.stream.listen((_) => sortie.add(deLaConversation()));
      },
      onCancel: () => abonnement?.cancel(),
    );
    return sortie.stream;
  }

  @override
  Stream<ChatMessage> messagesLivres(String conversationId) =>
      _livres.stream.where((m) => m.conversationId == conversationId);

  @override
  Future<void> renvoyer(String idLocal) async => renvois.add(idLocal);

  @override
  Future<void> abandonnerEnvoi(String idLocal) async => abandons.add(idLocal);

  @override
  Future<void> confirmerEnvois(Set<String> idsLocaux) async => confirmations.add(idsLocaux);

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
