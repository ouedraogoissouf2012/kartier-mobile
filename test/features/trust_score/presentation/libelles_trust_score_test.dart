import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/trust_score/domain/entities/trust_score.dart';
import 'package:kartier_mobile/features/trust_score/presentation/libelles_trust_score.dart';

import '../fakes/trust_scores_exemples.dart';

FacteurTrustScore _facteur(
  CritereTrustScore critere,
  StatutFacteur statut, {
  double? valeur,
  int? observations,
}) =>
    FacteurTrustScore(critere: critere, poids: 30, statut: statut, valeur: valeur, observations: observations);

void main() {
  group('critère', () {
    test('chaque critère a un libellé compréhensible', () {
      expect(CritereTrustScore.values.map(LibellesTrustScore.critere), [
        'Note des clients',
        'Missions menées à terme',
        'Rapidité de réponse',
        'Compte vérifié',
        'Absence de litiges',
      ]);
    });

    test('poids nominal, sans coupure de ligne avant le signe %', () {
      expect(LibellesTrustScore.poids(30), 'poids 30 %');
    });
  });

  group('valeurSur100', () {
    test('au dixième, virgule décimale ; entier sans décimale', () {
      expect(LibellesTrustScore.valeurSur100(81.3), '81,3');
      expect(LibellesTrustScore.valeurSur100(80), '80');
      expect(LibellesTrustScore.valeurSur100(0), '0');
      expect(LibellesTrustScore.valeurSur100(100), '100');
    });
  });

  group('détail d’un critère', () {
    test('disponible : valeur sur 100 et observations accordées', () {
      expect(
        LibellesTrustScore.detail(_facteur(CritereTrustScore.note, StatutFacteur.disponible,
            valeur: 81.3, observations: 4)),
        '81,3 / 100 · 4 avis',
      );
      expect(
        LibellesTrustScore.detail(_facteur(CritereTrustScore.completion, StatutFacteur.disponible,
            valeur: 80, observations: 5)),
        '80 / 100 · 5 demandes clôturées',
      );
      expect(
        LibellesTrustScore.detail(_facteur(CritereTrustScore.litiges, StatutFacteur.disponible,
            valeur: 100, observations: 3)),
        '100 / 100 · 3 prestations',
      );
    });

    test('insuffisant : trop peu de données, avec leur nombre au singulier ou au pluriel', () {
      expect(
        LibellesTrustScore.detail(
            _facteur(CritereTrustScore.note, StatutFacteur.insuffisant, observations: 2)),
        'Pas encore assez de données (2 avis)',
      );
      expect(
        LibellesTrustScore.detail(
            _facteur(CritereTrustScore.completion, StatutFacteur.insuffisant, observations: 1)),
        'Pas encore assez de données (1 demande clôturée)',
      );
      expect(
        LibellesTrustScore.detail(
            _facteur(CritereTrustScore.litiges, StatutFacteur.insuffisant, observations: 2)),
        'Pas encore assez de données (2 prestations)',
      );
    });

    test('insuffisant sans aucune observation : aucune donnée', () {
      expect(
        LibellesTrustScore.detail(
            _facteur(CritereTrustScore.note, StatutFacteur.insuffisant, observations: 0)),
        'Aucune donnée pour l’instant',
      );
    });

    test('indisponible : pas encore mesuré, sans inventer de valeur', () {
      expect(
        LibellesTrustScore.detail(_facteur(CritereTrustScore.tempsReponse, StatutFacteur.indisponible)),
        'Pas encore mesuré sur Kartier',
      );
    });

    test('vérification : oui, non, ou inconnu', () {
      expect(
        LibellesTrustScore.detail(_facteur(CritereTrustScore.verification, StatutFacteur.disponible,
            valeur: 100, observations: 1)),
        'Oui, par l’équipe Kartier',
      );
      expect(
        LibellesTrustScore.detail(_facteur(CritereTrustScore.verification, StatutFacteur.disponible,
            valeur: 0, observations: 1)),
        'Pas encore vérifié',
      );
      expect(
        LibellesTrustScore.detail(
            _facteur(CritereTrustScore.verification, StatutFacteur.indisponible)),
        'Information indisponible',
      );
    });
  });

  group('explication du score', () {
    test('calculé sur une partie des critères : la couverture est dite', () {
      expect(LibellesTrustScore.explication(trustScoreCalcule(couverture: 70)),
          'Calculé sur 70 % des critères : les autres manquent encore de données.');
    });

    test('calculé sur tous les critères', () {
      expect(LibellesTrustScore.explication(trustScoreCalcule(couverture: 100)),
          'Calculé sur l’ensemble des critères.');
    });

    test('non calculé : pas encore de score, sans jugement', () {
      expect(LibellesTrustScore.explication(trustScoreNonCalcule()),
          'Pas encore de score : il faut plus d’activité sur Kartier pour le calculer.');
    });
  });

  group('jauge (lecteur d’écran)', () {
    test('score lu « sur 100 », ou absence de score', () {
      expect(LibellesTrustScore.jauge(72), 'Score de confiance : 72 sur 100');
      expect(LibellesTrustScore.jauge(null), 'Score de confiance : pas encore de score');
    });
  });
}
