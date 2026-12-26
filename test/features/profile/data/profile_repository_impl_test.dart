import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/profile/data/datasources/profile_remote_datasource.dart';
import 'package:kartier_mobile/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:kartier_mobile/features/services/domain/entities/service_offert.dart';

import '../../../helpers/fake_http_client_adapter.dart';
import '../fakes/reponses_backend_profil.dart';

const _cheminProfil = '/users/$idPrestataireProfil/profile';

void main() {
  late FakeHttpClientAdapter adaptateur;
  late ProfileRepositoryImpl depot;

  setUp(() {
    adaptateur = FakeHttpClientAdapter();
    depot = ProfileRepositoryImpl(ProfileRemoteDatasource(dioDeTest(adaptateur)));
  });

  group('getProfile (profil public)', () {
    test('GET /users/{id}/profile : identité, note, services et avis révélés décodés', () async {
      adaptateur.repondre('GET', _cheminProfil, corps: profilPrestataireBackend());

      final profil = await depot.getProfile(idPrestataireProfil);

      expect(adaptateur.requetes.single.path, _cheminProfil);
      expect(profil.id, idPrestataireProfil);
      expect(profil.nom, 'Awa Koné');
      expect(profil.quartierNom, 'Cocody, Abidjan');
      expect(profil.photoUrl, isNull);
      expect(profil.noteMoyenne, 4.25);
      expect(profil.nbEvaluations, 4);

      expect(profil.services.map((s) => s.titre), ['Réparation de fuites', 'Soutien scolaire en maths']);
      final [plomberie, cours] = profil.services;
      expect(plomberie.categorie, CategorieService.plomberie);
      expect(plomberie.tarif, 15000);
      expect(plomberie.disponible, isTrue);
      expect(plomberie.prestataireId, idPrestataireProfil);
      expect(cours.categorie, CategorieService.coursParticuliers);
      expect(cours.tarif, isNull);
      expect(cours.disponible, isFalse);

      expect(profil.evaluations.map((e) => e.note), [5, 4, 4, 4]);
      final [premier, second, ..._] = profil.evaluations;
      expect(premier.evaluateurNom, 'Yao Kouassi');
      expect(premier.commentaire, 'Travail soigné, ponctuelle.');
      expect(premier.createdAt, DateTime(2026, 12, 20, 14, 30));
      expect(second.commentaire, isNull);
      expect(second.createdAt, DateTime(2026, 12, 18, 9, 5, 12, 345, 678));
    });

    test('nouveau prestataire : ni service, ni avis, moyenne absente', () async {
      final corps = profilNouveauBackend(id: idPrestataireProfil);
      adaptateur.repondre('GET', _cheminProfil, corps: corps);

      final profil = await depot.getProfile(idPrestataireProfil);

      expect(profil.services, isEmpty);
      expect(profil.evaluations, isEmpty);
      expect(profil.noteMoyenne, isNull);
      expect(profil.nbEvaluations, 0);
      expect(profil.quartierNom, isNull);
    });

    test('hors ligne : NetworkFailure', () async {
      adaptateur.couperReseau('GET', _cheminProfil);

      await expectLater(depot.getProfile(idPrestataireProfil), throwsA(isA<NetworkFailure>()));
    });

    test('404 : NotFoundFailure', () async {
      adaptateur.repondre('GET', _cheminProfil,
          statut: 404, corps: {'status': 404, 'message': 'Utilisateur introuvable'});

      await expectLater(depot.getProfile(idPrestataireProfil), throwsA(isA<NotFoundFailure>()));
    });

    test('identifiant inconnu (500 du backend actuel) : ServerFailure', () async {
      adaptateur.repondre('GET', _cheminProfil, statut: 500, corps: erreurInterneBackend);

      await expectLater(depot.getProfile(idPrestataireProfil), throwsA(isA<ServerFailure>()));
    });
  });

  group('mon profil et mes statistiques', () {
    test('GET /users/me : mon profil', () async {
      adaptateur.repondre('GET', '/users/me', corps: profilPrestataireBackend());

      final profil = await depot.getMyProfile();

      expect(profil.id, idPrestataireProfil);
      expect(profil.services, hasLength(2));
    });

    test('GET /users/me hors ligne : NetworkFailure', () async {
      adaptateur.couperReseau('GET', '/users/me');

      await expectLater(depot.getMyProfile(), throwsA(isA<NetworkFailure>()));
    });

    test('GET /users/me/stats : compteurs du prestataire', () async {
      adaptateur.repondre('GET', '/users/me/stats', corps: statsBackend);

      final stats = await depot.getMesStats();

      expect(stats.totalDemandes, 12);
      expect(stats.demandesAcceptees, 3);
      expect(stats.demandesTerminees, 7);
      expect(stats.demandesRefusees, 2);
      expect(stats.tauxAcceptation, 83);
    });

    test('GET /users/me/stats en erreur serveur : ServerFailure', () async {
      adaptateur.repondre('GET', '/users/me/stats', statut: 500, corps: erreurInterneBackend);

      await expectLater(depot.getMesStats(), throwsA(isA<ServerFailure>()));
    });
  });
}
