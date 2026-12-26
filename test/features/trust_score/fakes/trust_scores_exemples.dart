import 'package:kartier_mobile/features/trust_score/domain/entities/trust_score.dart';

// Entités du domaine équivalentes aux corps de `reponses_backend_trust_score.dart`, pour
// les tests de présentation qui n'ont pas besoin de la pile réseau.

TrustScore trustScoreCalcule({int score = 85, int couverture = 70, bool verifie = true}) => TrustScore(
      statut: StatutTrustScore.calcule,
      score: score,
      couverture: couverture,
      facteurs: [
        const FacteurTrustScore(
          critere: CritereTrustScore.note,
          poids: 30,
          statut: StatutFacteur.disponible,
          valeur: 81.3,
          observations: 4,
        ),
        const FacteurTrustScore(
          critere: CritereTrustScore.completion,
          poids: 25,
          statut: StatutFacteur.disponible,
          valeur: 80,
          observations: 5,
        ),
        const FacteurTrustScore(
          critere: CritereTrustScore.tempsReponse,
          poids: 15,
          statut: StatutFacteur.indisponible,
        ),
        FacteurTrustScore(
          critere: CritereTrustScore.verification,
          poids: 15,
          statut: StatutFacteur.disponible,
          valeur: verifie ? 100 : 0,
          observations: 1,
        ),
        const FacteurTrustScore(
          critere: CritereTrustScore.litiges,
          poids: 15,
          statut: StatutFacteur.insuffisant,
          observations: 2,
        ),
      ],
    );

TrustScore trustScoreNonCalcule({bool verifie = false}) => TrustScore(
      statut: StatutTrustScore.nonCalcule,
      score: null,
      couverture: 0,
      facteurs: [
        const FacteurTrustScore(
          critere: CritereTrustScore.note,
          poids: 30,
          statut: StatutFacteur.insuffisant,
          observations: 0,
        ),
        const FacteurTrustScore(
          critere: CritereTrustScore.completion,
          poids: 25,
          statut: StatutFacteur.insuffisant,
          observations: 1,
        ),
        const FacteurTrustScore(
          critere: CritereTrustScore.tempsReponse,
          poids: 15,
          statut: StatutFacteur.indisponible,
        ),
        FacteurTrustScore(
          critere: CritereTrustScore.verification,
          poids: 15,
          statut: StatutFacteur.disponible,
          valeur: verifie ? 100 : 0,
          observations: 1,
        ),
        const FacteurTrustScore(
          critere: CritereTrustScore.litiges,
          poids: 15,
          statut: StatutFacteur.insuffisant,
          observations: 0,
        ),
      ],
    );
