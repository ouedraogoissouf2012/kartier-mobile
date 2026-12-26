import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/trust_score/domain/entities/trust_score.dart';

import '../fakes/trust_scores_exemples.dart';

void main() {
  group('TrustScore', () {
    test('estCalcule suit le statut', () {
      expect(trustScoreCalcule().estCalcule, isTrue);
      expect(trustScoreNonCalcule().estCalcule, isFalse);
    });

    test('facteur : le détail d’un critère, ou null s’il est absent de la réponse', () {
      final score = trustScoreCalcule();
      expect(score.facteur(CritereTrustScore.completion)?.valeur, 80);

      const sansNote = TrustScore(
        statut: StatutTrustScore.nonCalcule,
        score: null,
        couverture: 0,
        facteurs: [],
      );
      expect(sansNote.facteur(CritereTrustScore.note), isNull);
    });

    group('compteVerifie (vérification par l’équipe Kartier, métrique VERIFICATION)', () {
      test('100 : vérifié, que le score soit calculé ou non', () {
        expect(trustScoreCalcule(verifie: true).compteVerifie, isTrue);
        expect(trustScoreNonCalcule(verifie: true).compteVerifie, isTrue);
      });

      test('0 : non vérifié', () {
        expect(trustScoreCalcule(verifie: false).compteVerifie, isFalse);
        expect(trustScoreNonCalcule(verifie: false).compteVerifie, isFalse);
      });

      test('métrique absente ou sans valeur : inconnu, jamais « non vérifié » par défaut', () {
        const absente = TrustScore(
          statut: StatutTrustScore.nonCalcule,
          score: null,
          couverture: 0,
          facteurs: [],
        );
        const sansValeur = TrustScore(
          statut: StatutTrustScore.nonCalcule,
          score: null,
          couverture: 0,
          facteurs: [
            FacteurTrustScore(
              critere: CritereTrustScore.verification,
              poids: 15,
              statut: StatutFacteur.indisponible,
            ),
          ],
        );
        expect(absente.compteVerifie, isNull);
        expect(sansValeur.compteVerifie, isNull);
      });
    });

    test('égalité par valeur (états de cubit comparables)', () {
      expect(trustScoreCalcule(), trustScoreCalcule());
      expect(trustScoreCalcule(verifie: true), isNot(trustScoreCalcule(verifie: false)));
    });
  });
}
