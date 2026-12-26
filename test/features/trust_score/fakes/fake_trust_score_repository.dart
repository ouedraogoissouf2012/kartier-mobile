import 'dart:async';

import 'package:kartier_mobile/features/trust_score/domain/entities/trust_score.dart';
import 'package:kartier_mobile/features/trust_score/domain/repositories/trust_score_repository.dart';

import 'trust_scores_exemples.dart';

/// Substitut en mémoire de [TrustScoreRepository] : réponse ou erreur programmable, lecture
/// retenue à la demande (pour observer l'état de chargement), appels enregistrés.
class FakeTrustScoreRepository implements TrustScoreRepository {
  FakeTrustScoreRepository({TrustScore? reponse}) : reponse = reponse ?? trustScoreCalcule();

  TrustScore reponse;

  /// Levée à la place de la réponse quand elle n'est pas nulle (Failure, ou erreur inattendue).
  Object? erreur;

  /// Si elle est fixée, chaque lecture attend qu'elle soit complétée.
  Completer<void>? lectureRetenue;

  final List<String> appels = [];

  @override
  Future<TrustScore> getTrustScore(String prestataireId) async {
    appels.add(prestataireId);
    final retenue = lectureRetenue;
    if (retenue != null) await retenue.future;
    final echec = erreur;
    if (echec != null) throw echec;
    return reponse;
  }
}
