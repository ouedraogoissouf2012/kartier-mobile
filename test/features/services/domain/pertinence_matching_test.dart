import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/services/domain/entities/pertinence_matching.dart';

import '../fakes/pertinences_exemples.dart';

void main() {
  group('points apportés par un critère : poids × valeur / 100 (lecture du détail du serveur)', () {
    test('valeurs du serveur (ServiceControllerTest) : 26,25 · 21,25 · 10 · 13,34', () {
      expect(pertinenceNote.mesures.map((m) => m.points), [
        closeTo(26.25, 1e-9),
        closeTo(21.25, 1e-9),
        closeTo(10, 1e-9),
        closeTo(13.34, 1e-9),
      ]);
    });

    test('bornes : valeur 0 → 0 point, valeur 100 → tout le poids', () {
      const nulle = MesureCritereMatching(critere: CritereMatching.historique, poids: 20, valeur: 0);
      const pleine = MesureCritereMatching(critere: CritereMatching.disponibilite, poids: 20, valeur: 100);

      expect(nulle.points, 0);
      expect(pleine.points, 20);
    });

    test('valeur neutre (Trust Score non calculé) : ses points comptent comme le serveur les a comptés', () {
      final neutre = pertinenceNouveau.mesures[1];

      expect(neutre.neutre, isTrue);
      expect(neutre.points, closeTo(12.5, 1e-9));
    });
  });

  group('égalité de valeur', () {
    test('deux pertinences identiques sont égales, une seule différence les distingue', () {
      const copie = PertinenceMatching(
        score: 70.8,
        rayonKm: 5,
        trustScore: 85,
        demandesEnCours: 1,
        collaborations: 2,
        mesures: [
          MesureCritereMatching(critere: CritereMatching.distance, poids: 35, valeur: 75),
          MesureCritereMatching(critere: CritereMatching.trustScore, poids: 25, valeur: 85),
          MesureCritereMatching(critere: CritereMatching.disponibilite, poids: 20, valeur: 50),
          MesureCritereMatching(critere: CritereMatching.historique, poids: 20, valeur: 66.7),
        ],
      );

      expect(copie, pertinenceNote);
      expect(copie, isNot(pertinenceNouveau));
    });

    test('une pertinence se distingue par chacun de ses champs', () {
      PertinenceMatching variante({
        double score = 70.8,
        double rayonKm = 5,
        int? trustScore = 85,
        int demandesEnCours = 1,
        int collaborations = 2,
        List<MesureCritereMatching>? mesures,
      }) =>
          PertinenceMatching(
            score: score,
            rayonKm: rayonKm,
            trustScore: trustScore,
            demandesEnCours: demandesEnCours,
            collaborations: collaborations,
            mesures: mesures ?? pertinenceNote.mesures,
          );

      expect(variante(), pertinenceNote);
      expect(variante(score: 70.9), isNot(pertinenceNote));
      expect(variante(rayonKm: 10), isNot(pertinenceNote));
      expect(variante(trustScore: null), isNot(pertinenceNote));
      expect(variante(demandesEnCours: 2), isNot(pertinenceNote));
      expect(variante(collaborations: 3), isNot(pertinenceNote));
      expect(variante(mesures: pertinenceNote.mesures.reversed.toList()), isNot(pertinenceNote));
    });

    test('une mesure se distingue par chacun de ses champs', () {
      const base = MesureCritereMatching(critere: CritereMatching.trustScore, poids: 25, valeur: 50);

      expect(base, const MesureCritereMatching(critere: CritereMatching.trustScore, poids: 25, valeur: 50));
      expect(base, isNot(const MesureCritereMatching(critere: null, poids: 25, valeur: 50)));
      expect(base, isNot(const MesureCritereMatching(critere: CritereMatching.trustScore, poids: 20, valeur: 50)));
      expect(base, isNot(const MesureCritereMatching(critere: CritereMatching.trustScore, poids: 25, valeur: 51)));
      expect(
        base,
        isNot(const MesureCritereMatching(critere: CritereMatching.trustScore, poids: 25, valeur: 50, neutre: true)),
      );
    });
  });
}
