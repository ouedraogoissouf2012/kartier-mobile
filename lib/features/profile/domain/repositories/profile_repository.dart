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
  Future<void> submitEvaluation({
    required String evalueId,
    required int note,
    String? commentaire,
    String? demandeId,
  });
}
