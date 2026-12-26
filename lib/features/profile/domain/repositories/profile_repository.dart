import '../entities/prestataire_profile.dart';

abstract class ProfileRepository {
  // Les trois lectures échouent avec une `Failure` typée (`core/error/failures.dart`) :
  // `NetworkFailure` hors ligne, `NotFoundFailure` sur un 404, `ServerFailure` sinon.

  /// Profil public : seuls les avis révélés par la revue en double aveugle y figurent.
  Future<PrestataireProfile> getProfile(String userId);
  Future<PrestataireProfile> getMyProfile();
  Future<PrestataireStats> getMesStats();
  Future<PrestataireProfile> updateProfile({
    String? nom,
    String? telephone,
    String? photoUrl,
    String? quartierId,
  });

  // La notation ne passe plus par le profil : `POST /users/evaluations` répond 410 depuis la revue
  // en double aveugle (backend #59). Elle se fait sur une demande terminée : `RevueRepository` (#11).
}
