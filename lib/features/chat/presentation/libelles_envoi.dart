import '../domain/entities/envoi_message.dart';
import '../domain/entities/message_en_attente.dart';

/// Textes de l'état d'envoi d'un message (#15).
abstract final class LibellesEnvoi {
  static String statut(MessageEnAttente message) => switch (message.envoi.etat) {
        EtatEnvoi.aEnvoyer => message.attendLeReseau ? 'En attente du réseau' : 'Envoi…',
        EtatEnvoi.enCours => 'Envoi…',
        EtatEnvoi.nonConfirme => 'Envoi non confirmé',
        EtatEnvoi.refuse => 'Non envoyé',
      };

  /// Le statut appelle-t-il une décision de l'utilisateur ?
  static bool demandeUneDecision(EtatEnvoi etat) => etat == EtatEnvoi.nonConfirme || etat == EtatEnvoi.refuse;

  static const indiceDecision = 'Toucher pour choisir';

  static const titreNonConfirme = 'Envoi non confirmé';
  static const explicationNonConfirme =
      'La connexion a été coupée pendant l’envoi : le message est peut-être déjà arrivé. '
      'Vérifiez la conversation avant de le renvoyer, pour ne pas l’envoyer deux fois.';
  static const renvoyer = 'Renvoyer quand même';

  static const titreRefuse = 'Message refusé';
  static const motifRefusInconnu = 'Le serveur a refusé ce message.';

  static const supprimer = 'Supprimer';
}
