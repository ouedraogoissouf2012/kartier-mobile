import 'package:equatable/equatable.dart';

/// Pourquoi une saisie ne peut pas être envoyée.
enum ErreurSaisieRevue {
  /// Aucune note choisie.
  noteAbsente,

  /// Note hors de [SaisieRevue.noteMin]..[SaisieRevue.noteMax].
  noteHorsBornes,

  /// Commentaire de plus de [SaisieRevue.commentaireLongueurMax] caractères (sans ses espaces de bord).
  commentaireTropLong,
}

/// Note et commentaire prêts à l'envoi. Seule [valider] en construit, et seulement d'une saisie
/// conforme : une saisie invalide ne peut pas atteindre le serveur.
///
/// Les règles sont celles du serveur (kartier-backend, `RevueDemande.valider` et
/// `SubmitEvaluationRequest`), qui reste l'arbitre (400) : elles évitent seulement d'envoyer une
/// saisie qu'il refuserait. Le commentaire est envoyé sans ses espaces de bord : la limite de
/// longueur du serveur s'applique au texte reçu, avant qu'il ne le nettoie à son tour.
final class SaisieRevue extends Equatable {
  const SaisieRevue._(this.note, this.commentaire);

  static const noteMin = 1;
  static const noteMax = 5;
  static const commentaireLongueurMax = 500;

  final int note;

  /// Sans espaces de bord ; absent si la saisie est vide.
  final String? commentaire;

  /// La saisie à envoyer, ou `null` si [note] ou [commentaire] enfreignent une règle.
  static SaisieRevue? valider({required int? note, required String commentaire}) {
    if (note == null || erreurNote(note) != null || erreurCommentaire(commentaire) != null) return null;
    final texte = commentaire.trim();
    return SaisieRevue._(note, texte.isEmpty ? null : texte);
  }

  static ErreurSaisieRevue? erreurNote(int? note) {
    if (note == null) return ErreurSaisieRevue.noteAbsente;
    if (note < noteMin || note > noteMax) return ErreurSaisieRevue.noteHorsBornes;
    return null;
  }

  static ErreurSaisieRevue? erreurCommentaire(String commentaire) =>
      commentaire.trim().length > commentaireLongueurMax ? ErreurSaisieRevue.commentaireTropLong : null;

  @override
  List<Object?> get props => [note, commentaire];
}
