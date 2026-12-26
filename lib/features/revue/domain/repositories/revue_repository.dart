import '../entities/revue_demande.dart';
import '../entities/saisie_revue.dart';

/// Revue en double aveugle d'une demande terminée, vue par l'utilisateur connecté
/// (kartier-backend #59 : `GET` et `POST /demandes/{id}/review`). Remplace la notation libre de
/// `POST /users/evaluations`, qui répond 410 depuis.
///
/// Chaque méthode échoue avec une `Failure` typée (`core/error/failures.dart`) :
/// `NetworkFailure` hors ligne, `UnauthorizedFailure` (401), `ForbiddenFailure` (403 : le lecteur
/// ne participe pas à la demande), `NotFoundFailure` (404 : demande inconnue), `ServerFailure`
/// pour toute autre erreur ou une réponse incohérente.
abstract class RevueRepository {
  /// La revue de [demandeId] telle que le serveur la montre à l'utilisateur, à son heure.
  Future<RevueDemande> consulter(String demandeId);

  /// Note l'autre participant de [demandeId] ; l'évalué n'est jamais choisi par l'application,
  /// le serveur le déduit de la demande. Rend la revue après la note.
  ///
  /// Échoue en plus avec une `ConflictFailure` (409 : demande non terminée, note déjà donnée,
  /// délai écoulé, aucune autre partie) ou une `ValidationFailure` (400 : saisie refusée), chacune
  /// avec le motif du serveur s'il en donne un.
  Future<RevueDemande> noter(String demandeId, SaisieRevue saisie);
}
