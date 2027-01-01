import '../domain/entities/echec_enregistrement.dart';
import '../domain/entities/regles_message_vocal.dart';
import 'viewmodels/enregistrement_vocal_cubit.dart';
import 'viewmodels/lecture_vocale_cubit.dart';

/// Textes des messages vocaux, en un seul endroit pour être relus et testés.
abstract final class LibellesVocal {
  static const enregistrer = 'Enregistrer un message vocal';
  static const envoyerTexte = 'Envoyer le message';
  static const enregistrementEnCours = 'Enregistrement en cours';
  static const annulerEnregistrement = 'Annuler l’enregistrement';
  static const arreterEnregistrement = 'Arrêter l’enregistrement';
  static const supprimerEnregistrement = 'Supprimer l’enregistrement';
  static const envoyer = 'Envoyer le message vocal';
  static const reessayerEnvoi = 'Réessayer l’envoi';
  static const ecouter = 'Écouter';
  static const mettreEnPause = 'Mettre en pause';
  static const chargement = 'Chargement du message vocal';
  static const positionLecture = 'Position de lecture';
  static const dureeMaxAtteinte = 'Durée maximale atteinte : 1 minute.';
  static const ouvrirReglages = 'Ouvrir les réglages';
  static const reglagesIndisponibles =
      'Les réglages n’ont pas pu s’ouvrir : allez dans Réglages > Applications > Kartier > Autorisations.';
  static const fermer = 'Fermer';

  /// « m:ss », secondes entières écoulées (une position de lecture, un chronomètre).
  static String duree(Duration duree) {
    final secondes = duree.isNegative ? 0 : duree.inSeconds;
    return '${secondes ~/ 60}:${(secondes % 60).toString().padLeft(2, '0')}';
  }

  /// Durée d'un message entier : au moins « 0:01 », comme le texte de repli du serveur.
  static String dureeMessage(Duration duree) =>
      LibellesVocal.duree(duree < const Duration(seconds: 1) ? const Duration(seconds: 1) : duree);

  /// « 0:12 / 1:00 » pendant l'enregistrement.
  static String chronometre(Duration ecoule) => '${duree(ecoule)} / ${duree(ReglesMessageVocal.dureeMax)}';

  /// Le chronomètre tel qu'un lecteur d'écran le lit.
  static String chronometreLu(Duration ecoule) =>
      '$enregistrementEnCours, ${_secondes(ecoule)} sur ${ReglesMessageVocal.dureeMax.inSeconds} secondes';

  /// Dernier message d'une conversation, dans la liste des conversations.
  static String apercuConversation(Duration duree) => 'Message vocal (${dureeMessage(duree)})';

  /// Annonce d'un message vocal dans la conversation, pour un lecteur d'écran.
  static String messageVocal(Duration duree) {
    final secondes = _secondes(duree) < 1 ? 1 : _secondes(duree);
    return 'Message vocal de $secondes seconde${secondes > 1 ? 's' : ''}';
  }

  static String envoiEnCours(double? part) =>
      part == null ? 'Envoi du message vocal…' : 'Envoi du message vocal… ${(part * 100).round()} %';

  static String echecEnregistrement(EchecEnregistrement echec) => switch (echec) {
        AccesMicroRefuse() => 'Kartier a besoin du micro pour enregistrer un message vocal. Si vous avez refusé '
            'définitivement, autorisez le micro dans les réglages.',
        MicroIndisponible() =>
          'Le micro n’est pas disponible (appel en cours, autre application). Réessayez dans un instant.',
        EnregistrementTropCourt() => 'Message trop court : enregistrez au moins une seconde.',
        EnregistrementVide() => 'Aucun son n’a été enregistré. Réessayez.',
        EnregistrementTropVolumineux() => 'L’enregistrement dépasse 2 Mo : il ne peut pas être envoyé.',
      };

  static String echecEnvoi(EchecEnvoiVocal echec) => switch (echec.cause) {
        CauseEchecEnvoiVocal.horsLigne => 'Pas de connexion : le message vocal n’est pas parti. Réessayez une fois '
            'connecté.',
        CauseEchecEnvoiVocal.refuse =>
          '${echec.motif ?? 'Le serveur a refusé ce message vocal.'} Supprimez-le et enregistrez-en un autre.',
        CauseEchecEnvoiVocal.tropVolumineux =>
          '${echec.motif ?? 'Le message vocal dépasse 2 Mo.'} Supprimez-le et enregistrez-en un plus court.',
        CauseEchecEnvoiVocal.accesRefuse => 'Vous ne pouvez pas écrire dans cette conversation.',
        CauseEchecEnvoiVocal.sessionExpiree => 'Votre session a expiré : reconnectez-vous pour envoyer ce message.',
        CauseEchecEnvoiVocal.inconnue => 'Le message vocal n’a pas pu être envoyé. Réessayez.',
      };

  static String echecLecture(EchecLecture echec) => switch (echec) {
        EchecLecture.horsLigne => 'Pas de connexion : ce message ne peut pas être écouté.',
        EchecLecture.indisponible => 'Ce message vocal n’est pas disponible.',
        EchecLecture.sessionExpiree => 'Session expirée : reconnectez-vous pour écouter ce message.',
        EchecLecture.illisible => 'Ce message vocal ne peut pas être lu sur cet appareil.',
        EchecLecture.inconnue => 'Lecture impossible pour l’instant. Réessayez.',
      };

  static int _secondes(Duration duree) => duree.isNegative ? 0 : duree.inSeconds;
}
