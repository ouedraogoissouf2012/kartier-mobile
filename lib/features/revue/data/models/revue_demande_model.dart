import '../../../../core/network/date_serveur.dart';
import '../../domain/entities/revue_demande.dart';
import '../../domain/entities/saisie_revue.dart';

/// Décodage de `RevueResponse` (kartier-backend, `GET` et `POST /demandes/{id}/review`).
///
/// La réponse est validée plutôt que lue par transtypages : une revue n'est jamais inventée ni
/// complétée par défaut. Un statut ou un rôle inconnu, une date mal écrite, une note hors de 1 à 5,
/// ou une combinaison que le serveur ne produit pas (« à noter » avec une note déjà donnée,
/// « révélée » sans note reçue…) lèvent une [FormatException] : l'écran présenterait sinon une
/// action que le serveur refuserait, ou un état qu'il ne décrit pas.
///
/// Seule tolérance : un champ inconnu (ajouté plus tard au serveur) est ignoré.
abstract final class RevueDemandeModel {
  static RevueDemande depuisJson(Object? corps) {
    if (corps is! Map<String, dynamic>) throw const FormatException('revue : objet JSON attendu');
    final demandeId = corps['demandeId'];
    if (demandeId is! String || demandeId.isEmpty) {
      throw FormatException('revue : identifiant de demande invalide : $demandeId');
    }
    final echeance = corps['echeance'];
    final revue = RevueDemande(
      demandeId: demandeId,
      role: _role(corps['role']),
      statut: _statut(corps['statut']),
      echeance: echeance == null ? null : dateDuServeur(echeance),
      noteDonnee: _note(corps['noteDonnee'], 'note donnée'),
      noteRecue: _note(corps['noteRecue'], 'note reçue'),
    );
    _verifierCoherence(revue);
    return revue;
  }

  static RoleRevue _role(Object? brut) => switch (brut) {
        'CLIENT' => RoleRevue.client,
        'PRESTATAIRE' => RoleRevue.prestataire,
        _ => throw FormatException('revue : rôle inconnu : $brut'),
      };

  static StatutRevue _statut(Object? brut) => switch (brut) {
        'NON_EVALUABLE' => StatutRevue.nonEvaluable,
        'A_NOTER' => StatutRevue.aNoter,
        'EN_ATTENTE' => StatutRevue.enAttente,
        'REVELEE' => StatutRevue.revelee,
        'CLOSE' => StatutRevue.close,
        _ => throw FormatException('revue : statut inconnu : $brut'),
      };

  static NoteRevue? _note(Object? brut, String nom) {
    if (brut == null) return null;
    if (brut is! Map<String, dynamic>) throw FormatException('$nom : objet JSON attendu');
    final note = brut['note'];
    if (note is! int || note < SaisieRevue.noteMin || note > SaisieRevue.noteMax) {
      throw FormatException('$nom : note de ${SaisieRevue.noteMin} à ${SaisieRevue.noteMax} attendue, reçu $note');
    }
    final commentaire = brut['commentaire'];
    if (commentaire != null && commentaire is! String) {
      throw FormatException('$nom : commentaire texte attendu, reçu $commentaire');
    }
    return NoteRevue(
      note: note,
      commentaire: commentaire as String?,
      soumiseLe: dateDuServeur(brut['soumiseLe']),
      reveleeLe: dateDuServeur(brut['reveleeLe']),
    );
  }

  /// Combinaisons produites par le serveur (`RevueDemande.vuePour`) : toute demande évaluable a une
  /// échéance ; une note reçue n'existe qu'une fois révélée ; « à noter » exclut une note donnée,
  /// « en attente » l'exige.
  static void _verifierCoherence(RevueDemande revue) {
    final statut = revue.statut;
    if (statut != StatutRevue.nonEvaluable && revue.echeance == null) {
      throw FormatException('revue $statut sans échéance');
    }
    if ((revue.noteRecue != null) != (statut == StatutRevue.revelee)) {
      throw FormatException('revue $statut ${revue.noteRecue == null ? 'sans' : 'avec une'} note reçue');
    }
    if (statut == StatutRevue.aNoter && revue.noteDonnee != null) {
      throw const FormatException('revue à noter avec une note déjà donnée');
    }
    if (statut == StatutRevue.enAttente && revue.noteDonnee == null) {
      throw const FormatException('revue en attente sans note donnée');
    }
  }
}
