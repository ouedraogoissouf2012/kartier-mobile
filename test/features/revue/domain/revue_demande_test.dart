import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/revue/domain/entities/revue_demande.dart';
import 'package:kartier_mobile/features/revue/presentation/demande_evaluee.dart';

import '../fakes/revues_exemples.dart';

void main() {
  group('RevueDemande.peutNoter', () {
    test('seulement « à noter » : le serveur accepte une note', () {
      expect(revueANoter().peutNoter, isTrue);
      for (final revue in [revueEnAttente(), revueRevelee(), revueClose(), revueNonEvaluable()]) {
        expect(revue.peutNoter, isFalse, reason: revue.statut.name);
      }
    });
  });

  group('égalité par valeur', () {
    test('revue et note', () {
      expect(revueEnAttente(), revueEnAttente());
      expect(revueEnAttente(), isNot(revueEnAttente(noteDonnee: noteExemple(note: 3))));
      expect(noteExemple(), noteExemple());
      expect(noteExemple(), isNot(noteExemple(commentaire: null)));
      expect(revueANoter(), isNot(revueANoter(role: RoleRevue.prestataire)));
    });
  });

  group('DemandeEvaluee.nomAutrePartie', () {
    const demande = DemandeEvaluee(id: 'd', titre: 't', clientNom: 'Yao Kouassi', prestataireNom: 'Awa Koné');

    test('le client voit son prestataire, le prestataire son client', () {
      expect(demande.nomAutrePartie(RoleRevue.client), 'Awa Koné');
      expect(demande.nomAutrePartie(RoleRevue.prestataire), 'Yao Kouassi');
    });

    test('nom absent ou vide : inconnu ; espaces de bord retirés', () {
      const sansNoms = DemandeEvaluee(id: 'd', titre: 't', clientNom: '  ', prestataireNom: null);
      expect(sansNoms.nomAutrePartie(RoleRevue.client), isNull);
      expect(sansNoms.nomAutrePartie(RoleRevue.prestataire), isNull);
      const avecEspaces = DemandeEvaluee(id: 'd', titre: 't', prestataireNom: ' Awa Koné ');
      expect(avecEspaces.nomAutrePartie(RoleRevue.client), 'Awa Koné');
    });
  });
}
