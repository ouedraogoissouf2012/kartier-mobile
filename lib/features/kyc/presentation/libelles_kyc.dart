import '../domain/entities/dossier_kyc.dart';
import '../domain/entities/echec_photo.dart';
import '../domain/entities/regles_piece_identite.dart';
import '../domain/entities/statut_kyc.dart';
import 'viewmodels/apercu_kyc_cubit.dart';
import 'viewmodels/verification_identite_cubit.dart';

/// Ton d'un statut ou d'une annonce : il choisit les jetons de couleur (`CouleursStatut`) et l'icône.
enum TonKyc { succes, attention, danger }

/// Conversion par défaut d'un instant vers l'heure locale de l'appareil.
DateTime heureLocaleDeLAppareil(DateTime instant) => instant.toLocal();

/// Textes de la vérification d'identité, en un seul endroit pour être relus et testés.
abstract final class LibellesKyc {
  static const titrePage = 'Vérification d’identité';
  static const titreSection = 'Votre pièce d’identité';
  static const conseils = 'Photographiez le recto de votre carte nationale d’identité en entier, à plat et bien '
      'éclairée, sans reflet : toutes les informations doivent être lisibles.';
  static const confidentialite = 'Seule l’équipe Kartier consulte votre pièce. L’application n’en garde aucune '
      'copie sur votre téléphone et retire de la photo sa position et ses autres métadonnées avant l’envoi.';
  static const prendrePhoto = 'Prendre une photo';
  static const choisirGalerie = 'Choisir dans la galerie';
  static const reprendrePhoto = 'Reprendre une photo';
  static const choisirAutre = 'Choisir une autre photo';
  static const retirerPhoto = 'Retirer la photo';
  static const envoyer = 'Envoyer la pièce';
  static const reessayerEnvoi = 'Réessayer l’envoi';
  static const ouvrirReglages = 'Ouvrir les réglages';
  static const reglagesIndisponibles =
      'Les réglages n’ont pas pu s’ouvrir : allez dans Réglages > Applications > Kartier > Autorisations.';
  static const reessayer = 'Réessayer';
  static const preparation = 'Préparation de la photo…';
  static const apercu = 'Aperçu de la photo de votre pièce d’identité';
  static const chargement = 'Chargement de votre vérification d’identité';
  static const titreMotif = 'Motif du refus';

  /// « 24 décembre 2026 », « 1er janvier 2027 », à l'heure locale de l'appareil.
  static String date(DateTime instant, {DateTime Function(DateTime instant) versHeureLocale = heureLocaleDeLAppareil}) {
    final local = versHeureLocale(instant);
    final jour = local.day == 1 ? '1er' : '${local.day}';
    return '$jour ${_mois[local.month - 1]} ${local.year}';
  }

  static String titreStatut(StatutKyc statut) => switch (statut) {
        StatutKyc.nonSoumis => 'Identité non vérifiée',
        StatutKyc.enAttente => 'Vérification en cours',
        StatutKyc.validee => 'Identité vérifiée',
        StatutKyc.refusee => 'Pièce refusée',
      };

  static TonKyc tonStatut(StatutKyc statut) => switch (statut) {
        StatutKyc.nonSoumis || StatutKyc.enAttente => TonKyc.attention,
        StatutKyc.validee => TonKyc.succes,
        StatutKyc.refusee => TonKyc.danger,
      };

  /// Ce que le statut signifie pour le prestataire, avec ses dates. Le motif d'un refus est affiché à
  /// part, tel que l'administrateur l'a écrit.
  static String descriptionStatut(
    DossierKyc dossier, {
    DateTime Function(DateTime instant) versHeureLocale = heureLocaleDeLAppareil,
  }) {
    String le(DateTime? instant) => instant == null ? '' : ' le ${date(instant, versHeureLocale: versHeureLocale)}';
    return switch (dossier.statut) {
      StatutKyc.nonSoumis => 'Envoyez une photo de votre carte nationale d’identité pour faire vérifier votre '
          'identité.',
      StatutKyc.enAttente => 'Votre pièce, envoyée${le(dossier.soumisLe)}, est en cours d’examen. Vous recevrez une '
          'notification dès la décision.',
      StatutKyc.validee => 'Votre identité a été vérifiée${le(dossier.decideLe)}.',
      StatutKyc.refusee => 'Votre pièce a été refusée${le(dossier.decideLe)}. Envoyez une nouvelle photo en tenant '
          'compte du motif.',
    };
  }

  /// Résumé sur le profil du prestataire.
  static String resume(EtatApercuKyc etat) => switch (etat) {
        ApercuKycChargement() => 'Chargement du statut…',
        ApercuKycIndisponible() => 'Statut indisponible pour l’instant',
        ApercuKycCharge(:final statut) => switch (statut) {
            StatutKyc.nonSoumis => 'À faire : envoyez votre pièce d’identité',
            StatutKyc.enAttente => 'En cours d’examen',
            StatutKyc.validee => 'Identité vérifiée',
            StatutKyc.refusee => 'Pièce refusée : envoyez-en une autre',
          },
      };

  static String echecPhoto(EchecPhoto echec) => switch (echec) {
        AccesCameraRefuse() => 'L’accès à l’appareil photo est refusé. Autorisez-le dans les réglages de Kartier, '
            'ou choisissez une photo dans la galerie.',
        AucuneCamera() => 'Aucune application d’appareil photo n’est disponible. Choisissez une photo dans la '
            'galerie.',
        PhotoIntrouvable() => 'La photo n’a pas pu être lue. Réessayez, ou choisissez-en une autre.',
        PhotoIllisible() => 'Ce format de photo n’est pas pris en charge (HEIC…), ou le fichier est abîmé. Prenez la '
            'photo avec l’appareil photo, ou choisissez une image JPEG ou PNG.',
        PhotoTropGrande(:final largeur, :final hauteur) => 'Cette photo est en trop haute définition '
            '(${(largeur * hauteur / 1000000).round()} Mpx). Prenez-la en définition standard, ou '
            'choisissez-en une autre.',
        PieceTropVolumineuse() => 'Même compressée, cette photo dépasse $_tailleMax. Choisissez-en une autre.',
      };

  static String echecEnvoi(EchecEnvoi echec) => switch (echec.cause) {
        CauseEchecEnvoi.horsLigne => 'Pas de connexion : la pièce n’est pas partie. Vérifiez votre connexion, puis '
            'réessayez.',
        CauseEchecEnvoi.pieceRefusee =>
          echec.motif ?? 'Le serveur n’accepte pas cette photo. Choisissez-en une autre.',
        CauseEchecEnvoi.tropVolumineuse =>
          echec.motif ?? 'Cette photo dépasse la taille acceptée ($_tailleMax). Choisissez-en une autre.',
        CauseEchecEnvoi.sessionExpiree => 'Votre session a expiré : reconnectez-vous pour envoyer votre pièce.',
        CauseEchecEnvoi.accesRefuse => 'La vérification d’identité est réservée aux comptes prestataires actifs.',
        CauseEchecEnvoi.inconnue => 'L’envoi n’a pas abouti. Réessayez dans un instant.',
      };

  static (String titre, String message) echecDossier(CauseEchecDossier cause) => switch (cause) {
        CauseEchecDossier.horsLigne => ('Pas de connexion', 'Vérifiez votre connexion, puis réessayez.'),
        CauseEchecDossier.sessionExpiree => (
            'Session expirée',
            'Reconnectez-vous pour consulter votre vérification d’identité.',
          ),
        CauseEchecDossier.accesRefuse => (
            'Réservé aux prestataires',
            'La vérification d’identité concerne les comptes prestataires actifs.',
          ),
        CauseEchecDossier.inconnue => (
            'Chargement impossible',
            'Votre dossier n’a pas pu être chargé. Réessayez dans un instant.',
          ),
      };

  /// Ce qu'il faut annoncer après un envoi ; `null` quand l'écran le montre déjà (échec) ou que rien
  /// n'a été fait.
  static (String message, TonKyc ton)? annonce(ResultatEnvoi resultat) => switch (resultat) {
        EnvoiReussi() => ('Pièce envoyée : elle sera examinée par l’équipe Kartier.', TonKyc.succes),
        EnvoiRefuse(:final motif) => (
            motif ?? 'Votre dossier a changé entre-temps : il est affiché à jour.',
            TonKyc.attention,
          ),
        EnvoiEchoue() || EnvoiIgnore() => null,
      };

  /// « Envoi en cours… », puis « Envoi en cours : 45 % » dès que la part envoyée est connue.
  static String progression(double? part) =>
      part == null ? 'Envoi en cours…' : 'Envoi en cours : ${(part * 100).round()} %';

  static final _tailleMax = '${ReglesPieceIdentite.standard.tailleMaxOctets ~/ (1024 * 1024)} Mo';

  static const _mois = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];
}
