import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/trust_score/domain/entities/apercu_trust_score.dart';
import 'package:kartier_mobile/features/trust_score/domain/entities/niveau_confiance.dart';

import '../fakes/trust_scores_exemples.dart';

void main() {
  group('ApercuTrustScore', () {
    test('calculé : le score, et le niveau lu dans ce score', () {
      final apercu = ApercuTrustScore.calcule(85);

      expect(apercu.score, 85);
      expect(apercu.estCalcule, isTrue);
      expect(apercu.niveau, NiveauConfiance.eleve);
      expect(ApercuTrustScore.calcule(39).niveau, NiveauConfiance.faible);
      expect(ApercuTrustScore.calcule(40).niveau, NiveauConfiance.moyen);
    });

    test('bornes du score acceptées : 0 et 100', () {
      expect(ApercuTrustScore.calcule(0).score, 0);
      expect(ApercuTrustScore.calcule(100).score, 100);
    });

    test('score hors de [0, 100] : refusé à la construction', () {
      expect(() => ApercuTrustScore.calcule(-1), throwsRangeError);
      expect(() => ApercuTrustScore.calcule(101), throwsRangeError);
    });

    test('pas encore calculé : ni score, ni niveau (jamais 0)', () {
      const apercu = ApercuTrustScore.nonCalcule();

      expect(apercu.score, isNull);
      expect(apercu.estCalcule, isFalse);
      expect(apercu.niveau, isNull);
      expect(apercu, isNot(ApercuTrustScore.calcule(0)));
    });

    test('égalité par valeur', () {
      expect(ApercuTrustScore.calcule(85), ApercuTrustScore.calcule(85));
      expect(ApercuTrustScore.calcule(85), isNot(ApercuTrustScore.calcule(84)));
      expect(const ApercuTrustScore.nonCalcule(), const ApercuTrustScore.nonCalcule());
    });
  });

  group('TrustScore.apercu', () {
    test('score calculé : le même score', () {
      expect(trustScoreCalcule(score: 63).apercu, ApercuTrustScore.calcule(63));
      expect(trustScoreCalcule(score: 85).apercu, ApercuTrustScore.calcule(85));
    });

    test('pas encore de score : non calculé', () {
      expect(trustScoreNonCalcule().apercu, const ApercuTrustScore.nonCalcule());
    });
  });
}
