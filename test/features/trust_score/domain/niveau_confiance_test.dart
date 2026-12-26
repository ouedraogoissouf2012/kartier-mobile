import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/trust_score/domain/entities/niveau_confiance.dart';

// Seuils de l'issue #10 : « rouge < 40, orange 40-70, vert > 70 ». Le serveur ne publie que
// le score : le niveau est une lecture propre à l'application, testée ici à ses bornes.

void main() {
  group('NiveauConfiance.duScore', () {
    test('seuils publiés : le niveau moyen va de 40 à 70 inclus', () {
      expect(NiveauConfiance.scoreMinMoyen, 40);
      expect(NiveauConfiance.scoreMaxMoyen, 70);
    });

    test('bornes : 0 et 39 faibles, 40 et 70 moyens, 71 et 100 élevés', () {
      expect(NiveauConfiance.duScore(0), NiveauConfiance.faible);
      expect(NiveauConfiance.duScore(39), NiveauConfiance.faible);
      expect(NiveauConfiance.duScore(40), NiveauConfiance.moyen);
      expect(NiveauConfiance.duScore(70), NiveauConfiance.moyen);
      expect(NiveauConfiance.duScore(71), NiveauConfiance.eleve);
      expect(NiveauConfiance.duScore(100), NiveauConfiance.eleve);
    });

    test('les 101 scores possibles : 40 faibles, 31 moyens, 30 élevés, sans retour en arrière',
        () {
      final niveaux = [for (var score = 0; score <= 100; score++) NiveauConfiance.duScore(score)];

      expect(niveaux.where((n) => n == NiveauConfiance.faible), hasLength(40));
      expect(niveaux.where((n) => n == NiveauConfiance.moyen), hasLength(31));
      expect(niveaux.where((n) => n == NiveauConfiance.eleve), hasLength(30));
      for (var score = 1; score <= 100; score++) {
        expect(niveaux[score].index, greaterThanOrEqualTo(niveaux[score - 1].index),
            reason: 'un meilleur score ne baisse jamais le niveau ($score)');
      }
    });

    test('hors de [0, 100] : refusé, jamais un niveau inventé', () {
      expect(() => NiveauConfiance.duScore(-1), throwsRangeError);
      expect(() => NiveauConfiance.duScore(101), throwsRangeError);
    });
  });
}
