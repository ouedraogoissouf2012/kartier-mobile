import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/demandes/data/datasources/demande_remote_datasource.dart';
import 'package:kartier_mobile/features/demandes/data/repositories/demande_repository_impl.dart';
import 'package:kartier_mobile/features/demandes/domain/entities/demande.dart';
import 'package:kartier_mobile/features/services/domain/entities/service_offert.dart';

import '../../../helpers/fake_http_client_adapter.dart';

/// DemandeResponse telle que le backend la renvoie.
Map<String, dynamic> _demandeBackend(
  String id, {
  String statut = 'OUVERTE',
  String categorie = 'PLOMBERIE',
  String? prestataireId = 'u-presta-1',
  String? description = 'Le robinet de la cuisine goutte',
  String? adresse = 'Cocody, rue des Jardins',
  double? latitude = 5.3599,
  double? longitude = -3.9877,
}) =>
    {
      'id': id,
      'clientId': 'u-client-1',
      'clientNom': 'Yao Kouassi',
      'prestataireId': prestataireId,
      'prestataireNom': prestataireId == null ? null : 'Awa Koné',
      'categorie': categorie,
      'titre': 'Fuite sous l’évier',
      'description': description,
      'adresse': adresse,
      'latitude': latitude,
      'longitude': longitude,
      'statut': statut,
      'createdAt': '2026-12-24T08:15:00',
      'updatedAt': '2026-12-24T09:00:00',
    };

void main() {
  late FakeHttpClientAdapter adaptateur;
  late DemandeRepositoryImpl depot;

  setUp(() {
    adaptateur = FakeHttpClientAdapter();
    depot = DemandeRepositoryImpl(DemandeRemoteDatasource(dioDeTest(adaptateur)));
  });

  group('createDemande', () {
    test('POST /demandes : n’envoie que les champs renseignés, catégorie au format API', () async {
      adaptateur.repondre('POST', '/demandes',
          statut: 201,
          corps: _demandeBackend('dem-1',
              categorie: 'COURS_PARTICULIERS',
              prestataireId: null,
              description: null,
              adresse: null,
              latitude: null,
              longitude: null));

      final demande = await depot.createDemande(
        categorie: CategorieService.coursParticuliers,
        titre: 'Soutien en maths',
      );

      expect(adaptateur.derniere('POST', '/demandes').data,
          {'categorie': 'COURS_PARTICULIERS', 'titre': 'Soutien en maths'});
      expect(demande.id, 'dem-1');
      expect(demande.categorie, CategorieService.coursParticuliers);
      expect(demande.statut, StatutDemande.ouverte);
      expect(demande.prestataireId, isNull);
    });

    test('POST /demandes : transmet prestataire, description, adresse et position', () async {
      adaptateur.repondre('POST', '/demandes', statut: 201, corps: _demandeBackend('dem-2'));

      await depot.createDemande(
        prestataireId: 'u-presta-1',
        categorie: CategorieService.plomberie,
        titre: 'Fuite sous l’évier',
        description: 'Le robinet de la cuisine goutte',
        adresse: 'Cocody, rue des Jardins',
        latitude: 5.3599,
        longitude: -3.9877,
      );

      expect(adaptateur.derniere('POST', '/demandes').data, {
        'categorie': 'PLOMBERIE',
        'titre': 'Fuite sous l’évier',
        'prestataireId': 'u-presta-1',
        'description': 'Le robinet de la cuisine goutte',
        'adresse': 'Cocody, rue des Jardins',
        'latitude': 5.3599,
        'longitude': -3.9877,
      });
    });

    test('refus du backend (400) : l’erreur est propagée', () async {
      adaptateur.repondre('POST', '/demandes', statut: 400, corps: {'status': 400});

      await expectLater(
        depot.createDemande(categorie: CategorieService.plomberie, titre: 'x'),
        throwsA(isA<DioException>().having((e) => e.response?.statusCode, 'statut', 400)),
      );
    });
  });

  group('lectures', () {
    test('getMesDemandes : GET /demandes/mes-demandes, décodage complet', () async {
      adaptateur.repondre('GET', '/demandes/mes-demandes',
          corps: [_demandeBackend('dem-1', statut: 'EN_COURS'), _demandeBackend('dem-2')]);

      final demandes = await depot.getMesDemandes();

      expect(demandes.map((d) => d.id), ['dem-1', 'dem-2']);
      final premiere = demandes.first;
      expect(premiere.statut, StatutDemande.enCours);
      expect(premiere.categorie, CategorieService.plomberie);
      expect(premiere.clientNom, 'Yao Kouassi');
      expect(premiere.prestataireNom, 'Awa Koné');
      expect(premiere.adresse, 'Cocody, rue des Jardins');
      expect(premiere.latitude, 5.3599);
      expect(premiere.longitude, -3.9877);
      expect(premiere.createdAt, DateTime(2026, 12, 24, 8, 15));
      expect(premiere.updatedAt, DateTime(2026, 12, 24, 9));
    });

    test('getDemandesRecues : GET /demandes/recues', () async {
      adaptateur.repondre('GET', '/demandes/recues', corps: [_demandeBackend('dem-3')]);

      final demandes = await depot.getDemandesRecues();

      expect(demandes.single.id, 'dem-3');
    });

    test('coordonnées entières dans le JSON : converties en double', () async {
      adaptateur.repondre('GET', '/demandes/recues',
          corps: [_demandeBackend('dem-3')..['latitude'] = 5..['longitude'] = -4]);

      final demande = (await depot.getDemandesRecues()).single;

      expect(demande.latitude, 5.0);
      expect(demande.longitude, -4.0);
    });

    test('hors ligne : l’erreur est propagée', () async {
      adaptateur.couperReseau('GET', '/demandes/mes-demandes');

      await expectLater(depot.getMesDemandes(), throwsA(isA<DioException>()));
    });
  });

  group('updateStatut', () {
    for (final (statut, valeurApi) in [
      (StatutDemande.enCours, 'EN_COURS'),
      (StatutDemande.terminee, 'TERMINEE'),
      (StatutDemande.annulee, 'ANNULEE'),
    ]) {
      test('PUT /demandes/{id}/statut avec « $valeurApi »', () async {
        adaptateur.repondre('PUT', '/demandes/dem-1/statut',
            corps: _demandeBackend('dem-1', statut: valeurApi));

        final demande = await depot.updateStatut(demandeId: 'dem-1', statut: statut);

        expect(adaptateur.derniere('PUT', '/demandes/dem-1/statut').data, {'statut': valeurApi});
        expect(demande.statut, statut);
      });
    }

    test('transition refusée par le backend (409) : l’erreur est propagée', () async {
      adaptateur.repondre('PUT', '/demandes/dem-1/statut', statut: 409, corps: {'status': 409});

      await expectLater(
        depot.updateStatut(demandeId: 'dem-1', statut: StatutDemande.terminee),
        throwsA(isA<DioException>().having((e) => e.response?.statusCode, 'statut', 409)),
      );
    });
  });
}
