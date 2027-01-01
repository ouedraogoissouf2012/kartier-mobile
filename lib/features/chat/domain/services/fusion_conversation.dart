import '../entities/envoi_message.dart';
import '../entities/message.dart';
import '../entities/message_en_attente.dart';

/// Une conversation telle qu'elle s'affiche : les messages du serveur, puis ceux de la file d'envoi
/// qu'il n'a pas encore confirmés.
class ConversationFusionnee {
  const ConversationFusionnee({required this.messages, required this.confirmes});

  final List<ChatMessage> messages;

  /// Envois [EtatEnvoi.nonConfirme] dont la livraison est prouvée par un message du serveur : la
  /// file peut les oublier.
  final Set<String> confirmes;
}

/// Assemble les messages du [serveur] et les [envois] de l'utilisateur [moi] (#15). Si le
/// [reseauIndisponible] (dernier essai de la file sans atteindre le serveur), les envois à faire
/// sont affichés « en attente du réseau ».
///
/// Rapprochement, faute de clé d'idempotence côté serveur : un envoi parti dont le sort est inconnu
/// ([EtatEnvoi.enCours], [EtatEnvoi.nonConfirme]) est livré si le serveur montre un message de
/// [moi], de même texte, qui n'était pas déjà dans la conversation au dépôt
/// ([EnvoiMessage.dejaVus]) et ne livre pas déjà un envoi plus ancien. Il n'est alors plus affiché en
/// attente : la conversation ne montre jamais un message deux fois. Un envoi [EtatEnvoi.aEnvoyer]
/// ou [EtatEnvoi.refuse] n'est jamais rapproché : il n'a pas atteint le serveur (ou l'utilisateur a
/// choisi de le renvoyer). Un message vocal ne livre jamais un envoi : la file n'envoie que du texte,
/// et le `contenu` d'un vocal n'est que le texte de repli du serveur (« Message vocal (0:12) »), qu'un
/// texte écrit mot pour mot ne doit pas croire arrivé.
///
/// Limite connue : un message identique écrit au même moment depuis un autre appareil peut être
/// pris pour la livraison ; le texte, lui, est bien arrivé.
ConversationFusionnee fusionnerConversation({
  required List<ChatMessage> serveur,
  required List<EnvoiMessage> envois,
  required String moi,
  bool reseauIndisponible = false,
}) {
  final utilises = <String>{};
  final confirmes = <String>{};
  final enAttente = <ChatMessage>[];
  final ordonnes = [...envois]..sort((a, b) => a.ordre.compareTo(b.ordre));

  for (final envoi in ordonnes) {
    if (envoi.etat == EtatEnvoi.enCours || envoi.etat == EtatEnvoi.nonConfirme) {
      final livraison = serveur.where((m) =>
          m is! MessageEnAttente &&
          !m.estVocal &&
          m.auteurId == moi &&
          m.contenu == envoi.contenu &&
          !envoi.dejaVus.contains(m.id) &&
          !utilises.contains(m.id));
      if (livraison.isNotEmpty) {
        utilises.add(livraison.first.id);
        if (envoi.etat == EtatEnvoi.nonConfirme) confirmes.add(envoi.idLocal);
        continue;
      }
    }
    enAttente.add(MessageEnAttente(
      envoi,
      auteurId: moi,
      attendLeReseau: reseauIndisponible && envoi.etat == EtatEnvoi.aEnvoyer,
    ));
  }

  return ConversationFusionnee(
    messages: [
      for (final m in serveur)
        if (m is! MessageEnAttente) m,
      ...enAttente,
    ],
    confirmes: confirmes,
  );
}
