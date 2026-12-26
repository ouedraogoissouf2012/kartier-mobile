import 'package:equatable/equatable.dart';

/// Rôle du lecteur dans la demande (`ParticipantDemande` du backend), indépendant du rôle de son
/// compte : il désigne l'autre partie, celle que le lecteur note.
enum RoleRevue { client, prestataire }

/// État de la revue pour le lecteur (`StatutRevue` du backend). Il ne dit jamais si l'autre
/// partie a noté tant que sa note n'est pas révélée.
enum StatutRevue {
  /// Demande non terminée, ou sans autre participant : rien à noter.
  nonEvaluable,

  /// Le lecteur n'a pas noté et l'échéance n'est pas atteinte, que l'autre partie ait noté ou non.
  aNoter,

  /// Le lecteur a noté ; l'autre partie pas encore ; l'échéance n'est pas atteinte.
  enAttente,

  /// La note de l'autre partie est révélée au lecteur : à la seconde note, ou à l'échéance.
  revelee,

  /// L'échéance est passée sans note de l'autre partie.
  close,
}

/// Une note de la revue, sans l'identité de son auteur : le lecteur sait qui est l'autre partie.
class NoteRevue extends Equatable {
  const NoteRevue({
    required this.note,
    this.commentaire,
    required this.soumiseLe,
    required this.reveleeLe,
  });

  /// De 1 à 5.
  final int note;
  final String? commentaire;
  final DateTime soumiseLe;

  /// Instant où la note devient visible de l'autre partie. Pour la note du lecteur encore en
  /// attente, c'est l'échéance : un instant à venir.
  final DateTime reveleeLe;

  @override
  List<Object?> get props => [note, commentaire, soumiseLe, reveleeLe];
}

/// Revue en double aveugle d'une demande terminée, telle que le lecteur a le droit de la voir
/// (`RevueResponse` du backend, #59) : sa propre note, toujours ; celle de l'autre partie,
/// seulement une fois révélée. Le serveur décide de tout, à son heure : l'application n'en
/// déduit rien.
class RevueDemande extends Equatable {
  const RevueDemande({
    required this.demandeId,
    required this.role,
    required this.statut,
    this.echeance,
    this.noteDonnee,
    this.noteRecue,
  });

  final String demandeId;
  final RoleRevue role;
  final StatutRevue statut;

  /// Fin du délai d'évaluation (clôture de la demande + 72 h, horloge du serveur) ; absente si la
  /// demande n'est pas terminée.
  final DateTime? echeance;

  /// La note du lecteur, s'il a noté.
  final NoteRevue? noteDonnee;

  /// La note de l'autre partie, seulement une fois révélée au lecteur.
  final NoteRevue? noteRecue;

  /// Le serveur accepte-t-il une note du lecteur ?
  bool get peutNoter => statut == StatutRevue.aNoter;

  @override
  List<Object?> get props => [demandeId, role, statut, echeance, noteDonnee, noteRecue];
}
