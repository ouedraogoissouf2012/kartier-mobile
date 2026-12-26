import 'envoi_message.dart';
import 'message.dart';

/// Un message que l'utilisateur a écrit et que le serveur n'a pas encore confirmé (#15), affiché
/// dans la conversation à la suite des messages du serveur, avec l'état de son [envoi].
///
/// C'est un [ChatMessage] : la conversation l'affiche comme les autres, à droite (auteur : moi),
/// daté de son dépôt. Son identifiant est préfixé (`local:`) pour ne jamais rencontrer celui d'un
/// message du serveur.
class MessageEnAttente extends ChatMessage {
  MessageEnAttente(this.envoi, {required super.auteurId, super.auteurNom = '', this.attendLeReseau = false})
      : super(
          id: '$prefixe${envoi.idLocal}',
          conversationId: envoi.conversationId,
          contenu: envoi.contenu,
          lu: false,
          createdAt: envoi.creeLe.toLocal(),
        );

  static const prefixe = 'local:';

  final EnvoiMessage envoi;

  /// À envoyer, mais le dernier essai de la file n'a pas atteint le serveur : il partira au retour du
  /// réseau.
  final bool attendLeReseau;

  /// Égalité par valeur : un état de conversation recomposé à l'identique n'est pas réémis.
  @override
  bool operator ==(Object other) =>
      other is MessageEnAttente &&
      other.envoi == envoi &&
      other.attendLeReseau == attendLeReseau &&
      other.auteurId == auteurId &&
      other.auteurNom == auteurNom;

  @override
  int get hashCode => Object.hash(envoi, attendLeReseau, auteurId, auteurNom);
}
