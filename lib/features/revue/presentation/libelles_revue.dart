import 'package:equatable/equatable.dart';

import '../../../core/error/cause_echec_chargement.dart';
import '../domain/entities/revue_demande.dart';
import '../domain/entities/saisie_revue.dart';
import 'viewmodels/revue_cubit.dart';

/// Ton d'une annonce : il choisit les jetons de couleur (`CouleursStatut`) et l'icône.
enum TonAnnonce { succes, attention, danger }

/// Message annoncé après une note envoyée ou refusée.
class AnnonceRevue extends Equatable {
  const AnnonceRevue(this.message, this.ton);

  final String message;
  final TonAnnonce ton;

  @override
  List<Object?> get props => [message, ton];
}

/// Conversion par défaut d'un instant vers l'heure locale de l'appareil.
DateTime heureLocaleDeLAppareil(DateTime instant) => instant.toLocal();

/// Textes de la feuille d'évaluation, en un seul endroit pour être relus et testés.
abstract final class LibellesRevue {
  /// « 28 décembre à 14:30 » à l'heure locale de l'appareil, avec l'année si ce n'est pas celle de
  /// [maintenant] (« 31 décembre 2025 à 23:59 »). [versHeureLocale] remplace la conversion de
  /// l'appareil (tests d'un autre fuseau).
  static String instant(
    DateTime instant, {
    required DateTime maintenant,
    DateTime Function(DateTime instant) versHeureLocale = heureLocaleDeLAppareil,
  }) {
    final local = versHeureLocale(instant);
    final jour = local.day == 1 ? '1er' : '${local.day}';
    final annee = local.year == versHeureLocale(maintenant).year ? '' : ' ${local.year}';
    final heure = '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return '$jour ${_mois[local.month - 1]}$annee à $heure';
  }

  /// L'autre partie de la demande, celle que le lecteur note.
  static String autrePartie(RoleRevue role) => switch (role) {
        RoleRevue.client => 'votre prestataire',
        RoleRevue.prestataire => 'votre client',
      };

  static String qualificatif(int note) => switch (note) {
        1 => 'Très mauvais',
        2 => 'Mauvais',
        3 => 'Correct',
        4 => 'Bien',
        _ => 'Excellent',
      };

  /// Libellé d'une étoile du sélecteur pour les lecteurs d'écran : « 4 étoiles sur 5 : Bien ».
  static String etoile(int note) =>
      '$note ${note == 1 ? 'étoile' : 'étoiles'} sur ${SaisieRevue.noteMax} : ${qualificatif(note)}';

  static String noteSur5(int note) => '$note/${SaisieRevue.noteMax}';

  static String noteSemantique(int note) => '$note sur ${SaisieRevue.noteMax}';

  static String erreurSaisie(ErreurSaisieRevue erreur) => switch (erreur) {
        ErreurSaisieRevue.noteAbsente ||
        ErreurSaisieRevue.noteHorsBornes =>
          'Choisissez une note de ${SaisieRevue.noteMin} à ${SaisieRevue.noteMax} étoiles.',
        ErreurSaisieRevue.commentaireTropLong =>
          'Votre commentaire dépasse ${SaisieRevue.commentaireLongueurMax} caractères.',
      };

  /// Ce qu'il faut annoncer après une note ; `null` si rien n'a été fait.
  static AnnonceRevue? annonce(ResultatNotation resultat) => switch (resultat) {
        NotationEnregistree() => const AnnonceRevue('Votre note est envoyée.', TonAnnonce.succes),
        NotationIgnoree() => null,
        NotationRefusee(:final motif) => AnnonceRevue(
            motif ?? 'Votre note n’a pas été enregistrée : l’évaluation de cette demande a changé.',
            TonAnnonce.attention,
          ),
        NotationEchouee(:final cause, :final motif) => AnnonceRevue(
            switch (cause) {
              CauseEchecNotation.horsLigne =>
                'Pas de connexion internet : votre note n’a pas été envoyée. Réessayez une fois connecté.',
              CauseEchecNotation.saisieRefusee =>
                motif ?? 'Votre note n’a pas été acceptée. Vérifiez-la, puis réessayez.',
              CauseEchecNotation.inaccessible =>
                'Cette demande ne vous est plus accessible : votre note n’a pas été envoyée.',
              CauseEchecNotation.inconnue => 'Votre note n’a pas pu être envoyée. Réessayez dans un instant.',
            },
            TonAnnonce.danger,
          ),
      };

  /// Titre et message d'un chargement en échec : ce qui s'est passé, jamais le texte technique.
  static (String, String) echecChargement(CauseEchecChargement cause) => switch (cause) {
        CauseEchecChargement.horsLigne => ('Pas de connexion internet', 'Vérifiez votre connexion, puis réessayez.'),
        CauseEchecChargement.introuvable => (
            'Évaluation indisponible',
            'Cette demande est introuvable, ou ne vous concerne pas.',
          ),
        CauseEchecChargement.inconnue => (
            'Évaluation indisponible',
            'L’évaluation n’a pas pu être chargée. Réessayez dans un instant.',
          ),
      };
}

const _mois = [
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
