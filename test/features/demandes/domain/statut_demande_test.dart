import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/demandes/domain/entities/demande.dart';
import 'package:kartier_mobile/features/services/domain/entities/service_offert.dart';

void main() {
  group('StatutDemande', () {
    // Valeurs de l'enum StatutDemande du backend (main).
    const valeursBackend = {
      'OUVERTE': StatutDemande.ouverte,
      'EN_COURS': StatutDemande.enCours,
      'TERMINEE': StatutDemande.terminee,
      'ANNULEE': StatutDemande.annulee,
    };

    test('chaque statut du backend est reconnu', () {
      valeursBackend.forEach((valeurApi, statut) {
        expect(StatutDemande.fromApi(valeurApi), statut, reason: valeurApi);
      });
    });

    test('chaque statut mobile est envoyé sous la valeur attendue par le backend', () {
      valeursBackend.forEach((valeurApi, statut) {
        expect(statut.apiValue, valeurApi, reason: '$statut');
      });
      expect(StatutDemande.values, hasLength(valeursBackend.length));
    });

    test('libellés affichés', () {
      expect(StatutDemande.values.map((s) => s.label),
          ['Ouverte', 'En cours', 'Terminée', 'Annulée']);
    });
  });

  group('CategorieService (catégorie d’une demande)', () {
    // Valeurs de l'enum CategorieService du backend (main).
    const valeursBackend = [
      'PLOMBERIE', 'ELECTRICITE', 'JARDINAGE', 'MENAGE', 'GARDIENNAGE',
      'COURS_PARTICULIERS', 'DEMENAGEMENT', 'PEINTURE', 'INFORMATIQUE',
      'CUISINE', 'BABY_SITTING', 'AUTRE',
    ];

    test('aller-retour exact avec chaque catégorie du backend', () {
      for (final valeurApi in valeursBackend) {
        expect(CategorieService.fromApi(valeurApi).apiValue, valeurApi);
      }
      expect(CategorieService.values.map((c) => c.apiValue), unorderedEquals(valeursBackend));
    });
  });
}
