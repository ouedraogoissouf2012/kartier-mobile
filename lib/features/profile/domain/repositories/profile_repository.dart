import '../../../../core/hors_ligne/lecture.dart';
import '../entities/prestataire_profile.dart';

abstract class ProfileRepository {
  // Les trois lectures échouent avec une `Failure` typée (`core/error/failures.dart`) :
  // `NetworkFailure` hors ligne, `NotFoundFailure` sur un 404, `ServerFailure` sinon.

  /// Profil public : seuls les avis révélés par la revue en double aveugle y figurent.
  Future<PrestataireProfile> getProfile(String userId);

  /// Mon profil. Serveur indisponible : la dernière copie enregistrée sur l'appareil, avec sa date
  /// (#15). Les profils des autres ([getProfile]) ne sont jamais copiés : ils portent l'email et le
  /// téléphone d'un tiers.
  Future<Lecture<PrestataireProfile>> getMyProfile();

  /// Mes statistiques (prestataire). Même repli hors ligne que [getMyProfile].
  Future<Lecture<PrestataireStats>> getMesStats();
  Future<PrestataireProfile> updateProfile({
    String? nom,
    String? telephone,
    String? photoUrl,
    String? quartierId,
  });

  // La notation ne passe plus par le profil : `POST /users/evaluations` répond 410 depuis la revue
  // en double aveugle (backend #59). Elle se fait sur une demande terminée : `RevueRepository` (#11).
}
