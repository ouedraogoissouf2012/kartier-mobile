import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/services/domain/entities/pertinence_matching.dart';
import 'package:kartier_mobile/features/services/presentation/pertinence/libelles_pertinence.dart';

import '../fakes/pertinences_exemples.dart';

/// [pertinenceNote] avec d'autres compteurs, rayon ou Trust Score.
PertinenceMatching _pertinence({
  double score = 70.8,
  double rayonKm = 5,
  int? trustScore = 85,
  int demandesEnCours = 1,
  int collaborations = 2,
}) =>
    PertinenceMatching(
      score: score,
      rayonKm: rayonKm,
      trustScore: trustScore,
      demandesEnCours: demandesEnCours,
      collaborations: collaborations,
      mesures: pertinenceNote.mesures,
    );

MesureCritereMatching _mesure(CritereMatching? critere, {int poids = 20, double valeur = 50, bool neutre = false}) =>
    MesureCritereMatching(critere: critere, poids: poids, valeur: valeur, neutre: neutre);

void main() {
  final service = serviceTrouve('s', pertinence: pertinenceNote, distanceKm: 1.25);

  group('pertinence sur la carte : arrondie à l’unité, comme le web (#36)', () {
    test('bouton : « Pertinence 71/100 »', () {
      expect(LibellesPertinence.bouton(pertinenceNote), 'Pertinence 71/100');
      expect(LibellesPertinence.bouton(pertinenceNouveau), 'Pertinence 64/100');
    });

    test('arrondi : 70,4 → 70 ; 70,5 → 71 ; bornes 0 et 100', () {
      expect(LibellesPertinence.bouton(_pertinence(score: 70.4)), 'Pertinence 70/100');
      expect(LibellesPertinence.bouton(_pertinence(score: 70.5)), 'Pertinence 71/100');
      expect(LibellesPertinence.bouton(_pertinence(score: 0)), 'Pertinence 0/100');
      expect(LibellesPertinence.bouton(_pertinence(score: 100)), 'Pertinence 100/100');
    });

    test('lecteur d’écran : « sur 100 » (jamais une barre oblique), et ce que fait le bouton', () {
      expect(LibellesPertinence.boutonSemantique(pertinenceNote), 'Pertinence : 71 sur 100. Pourquoi ce classement ?');
    });

    test('en-tête de l’explication', () {
      expect(LibellesPertinence.enTete(pertinenceNote), 'Pertinence : 71 / 100');
      expect(LibellesPertinence.enTeteSemantique(pertinenceNote), 'Pertinence : 71 sur 100');
    });
  });

  group('nom de chaque critère : ceux du web (#36)', () {
    test('quatre critères connus', () {
      expect(LibellesPertinence.critere(CritereMatching.distance), 'Proximité');
      expect(LibellesPertinence.critere(CritereMatching.trustScore), 'Trust Score');
      expect(LibellesPertinence.critere(CritereMatching.disponibilite), 'Disponibilité');
      expect(LibellesPertinence.critere(CritereMatching.historique), 'Historique avec vous');
    });

    test('critère inconnu de cette version : nommé sans être inventé', () {
      expect(LibellesPertinence.critere(null), 'Autre critère');
    });
  });

  group('ce que le serveur a mesuré, critère par critère', () {
    String? fait(MesureCritereMatching mesure, {PertinenceMatching? pertinence, double? distanceKm = 1.25}) =>
        LibellesPertinence.fait(
          mesure,
          pertinence: pertinence ?? pertinenceNote,
          service: serviceTrouve('s', distanceKm: distanceKm),
        );

    test('proximité : la distance et le rayon de la recherche', () {
      expect(fait(_mesure(CritereMatching.distance)), '1,3 km (rayon de 5 km)');
      expect(fait(_mesure(CritereMatching.distance), distanceKm: 0.5), '500 m (rayon de 5 km)');
      expect(
        fait(_mesure(CritereMatching.distance), pertinence: _pertinence(rayonKm: 2.5)),
        '1,3 km (rayon de 2,5 km)',
      );
    });

    test('proximité, distance inconnue : le rayon seul', () {
      expect(fait(_mesure(CritereMatching.distance), distanceKm: null), 'Rayon de 5 km');
    });

    test('Trust Score : le score du prestataire, ou « pas encore calculé : valeur neutre »', () {
      expect(fait(_mesure(CritereMatching.trustScore)), '85 / 100');
      expect(
        fait(_mesure(CritereMatching.trustScore, neutre: true), pertinence: _pertinence(trustScore: null)),
        'Pas encore calculé : valeur neutre',
      );
    });

    test('disponibilité : aucune, une, plusieurs demandes en cours', () {
      final mesure = _mesure(CritereMatching.disponibilite);
      expect(fait(mesure, pertinence: _pertinence(demandesEnCours: 0)), 'Aucune demande en cours');
      expect(fait(mesure, pertinence: _pertinence(demandesEnCours: 1)), '1 demande en cours');
      expect(fait(mesure, pertinence: _pertinence(demandesEnCours: 3)), '3 demandes en cours');
    });

    test('historique : aucune, une, plusieurs prestations réussies avec vous', () {
      final mesure = _mesure(CritereMatching.historique);
      expect(fait(mesure, pertinence: _pertinence(collaborations: 0)), 'Aucune prestation réussie avec vous');
      expect(fait(mesure, pertinence: _pertinence(collaborations: 1)), '1 prestation réussie avec vous');
      expect(fait(mesure, pertinence: _pertinence(collaborations: 2)), '2 prestations réussies avec vous');
    });

    test('critère inconnu : rien d’inventé ; seulement « valeur neutre » s’il l’est', () {
      expect(fait(_mesure(null)), isNull);
      expect(fait(_mesure(null, neutre: true)), 'Valeur neutre');
    });
  });

  group('points apportés : au dixième, sur le poids du critère (comme le web)', () {
    test('« 26,3 pts sur 35 », toujours une décimale', () {
      expect(pertinenceNote.mesures.map(LibellesPertinence.points), [
        '26,3 pts sur 35',
        '21,3 pts sur 25',
        '10,0 pts sur 20',
        '13,3 pts sur 20',
      ]);
    });

    test('bornes : 0,0 et le poids entier', () {
      expect(LibellesPertinence.points(_mesure(CritereMatching.historique, valeur: 0)), '0,0 pts sur 20');
      expect(LibellesPertinence.points(_mesure(CritereMatching.historique, valeur: 100)), '20,0 pts sur 20');
    });

    test('lecteur d’écran : « points » en toutes lettres', () {
      expect(LibellesPertinence.pointsSemantique(pertinenceNote.mesures.first), '26,3 points sur 35');
    });

    test('lecteur d’écran : « point » au singulier au-dessous de 2 (0,0 ; 1,0 ; 1,9), pluriel dès 2', () {
      String lu(double valeur) =>
          LibellesPertinence.pointsSemantique(_mesure(CritereMatching.historique, poids: 10, valeur: valeur));

      expect(lu(0), '0,0 point sur 10');
      expect(lu(10), '1,0 point sur 10');
      expect(lu(19), '1,9 point sur 10');
      expect(lu(20), '2,0 points sur 10');
      expect(lu(100), '10,0 points sur 10');
    });
  });

  group('une ligne de l’explication, lue d’un bloc', () {
    String ligne(MesureCritereMatching mesure, [PertinenceMatching? pertinence]) =>
        LibellesPertinence.ligneSemantique(mesure, pertinence: pertinence ?? pertinenceNote, service: service);

    test('critère, fait, points', () {
      expect(ligne(pertinenceNote.mesures[0]), 'Proximité : 1,3 km (rayon de 5 km). 26,3 points sur 35');
      expect(ligne(pertinenceNote.mesures[2]), 'Disponibilité : 1 demande en cours. 10,0 points sur 20');
    });

    test('Trust Score : « sur 100 », jamais la barre oblique', () {
      expect(ligne(pertinenceNote.mesures[1]), 'Trust Score : 85 sur 100. 21,3 points sur 25');
      expect(
        ligne(pertinenceNouveau.mesures[1], pertinenceNouveau),
        'Trust Score : Pas encore calculé : valeur neutre. 12,5 points sur 25',
      );
    });

    test('critère inconnu : son nom générique et ses points', () {
      expect(ligne(_mesure(null, poids: 10, valeur: 40)), 'Autre critère. 4,0 points sur 10');
    });
  });

  test('« Meilleure correspondance » et ce qu’elle veut dire', () {
    expect(LibellesPertinence.meilleureCorrespondance, 'Meilleure correspondance');
    expect(
      LibellesPertinence.sensMeilleureCorrespondance,
      'Meilleure correspondance : l’un des 3 résultats les plus pertinents de votre recherche.',
    );
  });
}
