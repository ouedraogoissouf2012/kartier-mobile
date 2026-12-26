import '../entities/dossier_kyc.dart';
import '../entities/piece_identite.dart';

/// Vérification d'identité du prestataire connecté (kartier-backend #8 : `GET /prestataires/kyc`,
/// `POST /prestataires/kyc/submit`). Le prestataire est toujours celui du jeton : aucune méthode ne
/// désigne un compte.
///
/// Chaque méthode échoue avec une `Failure` typée (`core/error/failures.dart`) : `NetworkFailure`
/// hors ligne, `UnauthorizedFailure` (401), `ForbiddenFailure` (403 : compte qui n'est pas un
/// prestataire, ou désactivé), `ServerFailure` pour toute autre erreur ou une réponse incohérente.
abstract class KycRepository {
  /// Le dossier du prestataire, `nonSoumis` s'il n'a encore rien envoyé.
  Future<DossierKyc> consulter();

  /// Envoie [piece] ; rend le dossier, désormais en attente d'examen. [progression] reçoit la part
  /// déjà envoyée, de 0 à 1.
  ///
  /// Échoue en plus avec une `ConflictFailure` (409 : examen en cours ou identité déjà vérifiée),
  /// une `ValidationFailure` (400 : pièce vide ou d'un format refusé), une `PayloadTooLargeFailure`
  /// (413 : au-delà de 5 Mo) ou une `UnsupportedMediaTypeFailure` (415), chacune avec le motif du
  /// serveur s'il en donne un.
  Future<DossierKyc> soumettre(PieceIdentite piece, {void Function(double part)? progression});
}
