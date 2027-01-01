import 'dart:async';

import 'package:kartier_mobile/features/chat/domain/entities/conversation.dart';

import 'fake_chat_repository.dart';

/// Identifiant d'une conversation tel que le serveur l'attribue (UUID).
const idConversationOuverte = '3f0c2a1e-5b7d-4c8e-9a6f-1d2e3c4b5a69';

/// Conversation telle que `POST /chat/conversations` la rend : l'utilisateur qui contacte en est le
/// client, le prestataire contacté l'interlocuteur.
Conversation conversationOuverte({
  String id = idConversationOuverte,
  String clientId = 'u-client-1',
  String prestataireId = 'p-1',
  String prestataireNom = 'Awa Koné',
}) =>
    Conversation(
      id: id,
      clientId: clientId,
      clientNom: 'Yao Kouassi',
      prestataireId: prestataireId,
      prestataireNom: prestataireNom,
      createdAt: DateTime(2026, 12, 26, 9),
    );

/// [FakeChatRepository] dont l'ouverture de conversation (« Contacter », #21) est programmable :
/// réponse, échec, réponse retenue, et chaque demande enregistrée. Historique, envoi et temps réel
/// restent ceux du substitut commun (la page de la conversation peut donc s'afficher).
class FakeChatRepositoryOuverture extends FakeChatRepository {
  /// Conversation rendue par le « serveur », qui retrouve la même à chaque demande.
  Conversation reponseOuverture = conversationOuverte();

  /// Levée à la place de la réponse quand elle n'est pas nulle (Failure, ou erreur inattendue).
  Object? erreurOuverture;

  /// Si elle est fixée, chaque demande attend qu'elle soit complétée.
  Completer<void>? ouvertureRetenue;

  final List<({String prestataireId, String? demandeId})> ouvertures = [];

  @override
  Future<Conversation> openConversation({required String prestataireId, String? demandeId}) async {
    ouvertures.add((prestataireId: prestataireId, demandeId: demandeId));
    final retenue = ouvertureRetenue;
    if (retenue != null) await retenue.future;
    final erreur = erreurOuverture;
    if (erreur != null) throw erreur;
    return reponseOuverture;
  }
}
