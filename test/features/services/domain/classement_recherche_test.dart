import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/services/domain/entities/classement_recherche.dart';
import 'package:kartier_mobile/features/services/domain/entities/pertinence_matching.dart';

import '../fakes/pertinences_exemples.dart';

void main() {
  group('« Meilleure correspondance » : les trois premiers résultats classés par le serveur', () {
    test('rangs 1, 2 et 3 : oui ; rang 4 et au-delà : non', () {
      final service = serviceTrouve('s', pertinence: pertinenceNote);

      expect(
        [for (var rang = 1; rang <= 6; rang++) ClassementRecherche.estMeilleureCorrespondance(service, rang: rang)],
        [true, true, true, false, false, false],
      );
    });

    test('le seuil est celui de l’issue : trois résultats', () {
      expect(ClassementRecherche.nombreMeilleuresCorrespondances, 3);
    });

    test('résultat sans pertinence lisible : jamais distingué, même premier (rien ne prouve son classement)', () {
      final sansPertinence = serviceTrouve('s');

      for (final rang in [1, 2, 3]) {
        expect(ClassementRecherche.estMeilleureCorrespondance(sansPertinence, rang: rang), isFalse, reason: '$rang');
      }
    });

    test('le score lui-même ne compte pas : un premier à 10/100 reste la meilleure correspondance trouvée', () {
      const faible = PertinenceFaible.valeur;
      final service = serviceTrouve('s', pertinence: faible);

      expect(ClassementRecherche.estMeilleureCorrespondance(service, rang: 1), isTrue);
    });

    test('un rang commence à 1 : 0 ou négatif est une erreur de l’appelant', () {
      final service = serviceTrouve('s', pertinence: pertinenceNote);

      expect(() => ClassementRecherche.estMeilleureCorrespondance(service, rang: 0), throwsRangeError);
      expect(() => ClassementRecherche.estMeilleureCorrespondance(service, rang: -1), throwsRangeError);
    });
  });
}

/// Une pertinence faible (10/100), pour montrer que la règle ne dépend que du rang.
abstract final class PertinenceFaible {
  static const valeur = PertinenceMatching(
    score: 10,
    rayonKm: 5,
    trustScore: 10,
    demandesEnCours: 4,
    collaborations: 0,
    mesures: [
      MesureCritereMatching(critere: CritereMatching.distance, poids: 35, valeur: 10),
      MesureCritereMatching(critere: CritereMatching.trustScore, poids: 25, valeur: 10),
      MesureCritereMatching(critere: CritereMatching.disponibilite, poids: 20, valeur: 20),
      MesureCritereMatching(critere: CritereMatching.historique, poids: 20, valeur: 0),
    ],
  );
}
