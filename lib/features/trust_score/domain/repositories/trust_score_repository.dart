import '../entities/trust_score.dart';

abstract class TrustScoreRepository {
  /// Trust Score du prestataire [prestataireId].
  ///
  /// Échoue avec une `Failure` typée (`core/error/failures.dart`) : `NetworkFailure` hors
  /// ligne, `NotFoundFailure` si le compte n'existe pas ou n'est pas prestataire,
  /// `ServerFailure` pour toute autre erreur ou une réponse incohérente.
  Future<TrustScore> getTrustScore(String prestataireId);
}
