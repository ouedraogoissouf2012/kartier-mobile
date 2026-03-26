import '../entities/prestataire_profile.dart';

abstract class ProfileRepository {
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
