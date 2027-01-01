import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/services/data/datasources/service_remote_datasource.dart';
import 'package:kartier_mobile/features/services/data/repositories/service_repository_impl.dart';
import 'package:kartier_mobile/features/services/domain/entities/service_offert.dart';
import 'package:kartier_mobile/features/trust_score/domain/entities/apercu_trust_score.dart';

import '../../../helpers/fake_http_client_adapter.dart';
import '../fakes/pertinences_exemples.dart';
import '../fakes/reponses_backend_recherche.dart';

void main() {
  late FakeHttpClientAdapter adaptateur;
  late ServiceRepositoryImpl depot;

  setUp(() {
    adaptateur = FakeHttpClientAdapter();
    depot = ServiceRepositoryImpl(ServiceRemoteDatasource(dioDeTest(adaptateur)));
  });

  /// Programme une recherche qui renvoie [resultats], et la lance autour d'Abidjan.
  Future<List<ServiceOffert>> rechercher(List<Object?> resultats) {
    adaptateur.repondre('GET', '/services/search', corps: resultats);
    return depot.searchNearby(latitude: 5.35, longitude: -3.98, rayonKm: 5, categorie: CategorieService.plomberie);
  }

  /// Trust Score décodé d'un résultat dont `detailMatching.trustScore` vaut [brut].
  Future<ApercuTrustScore?> trustScoreDecode(Object? brut) async =>
      (await rechercher([serviceTrouveAvecTrustScoreBackend(brut)])).single.prestataireTrustScore;

  group('recherche : Trust Score de chaque prestataire, lu dans la réponse', () {
    test('une seule requête pour toute la liste : aucun appel « trust-score » par carte', () async {
      final services = await rechercher([serviceTrouveNoteBackend(), serviceTrouveNouveauBackend()]);

      expect(services, hasLength(2));
      expect(adaptateur.requetes, hasLength(1));
      final requete = adaptateur.requetes.single;
      expect(requete.method, 'GET');
      expect(requete.path, '/services/search');
      expect(requete.queryParameters, {'lat': 5.35, 'lon': -3.98, 'rayon': 5.0, 'categorie': 'PLOMBERIE'});
    });

    test('score calculé : le Trust Score du prestataire (85), le reste du résultat intact', () async {
      final service = (await rechercher([serviceTrouveNoteBackend()])).single;

      expect(service.prestataireTrustScore, ApercuTrustScore.calcule(85));
      expect(service.id, idServiceNote);
      expect(service.prestataireId, idPrestataireYao);
      expect(service.prestataireNom, 'Yao Plomberie');
      expect(service.titre, 'Réparation de fuite');
      expect(service.categorie, CategorieService.plomberie);
      expect(service.tarif, 15000);
      expect(service.distanceKm, 1.25);
      expect(service.prestataireVerifie, isTrue);
    });

    test('score non calculé (null) : « pas encore de score », jamais 0', () async {
      final service = (await rechercher([serviceTrouveNouveauBackend()])).single;

      expect(service.prestataireTrustScore, const ApercuTrustScore.nonCalcule());
      expect(service.prestataireTrustScore?.score, isNull);
      expect(service.prestataireNom, 'Ibrahim Diallo');
    });

    test('bornes du score acceptées : 0 et 100', () async {
      expect(await trustScoreDecode(0), ApercuTrustScore.calcule(0));
      expect(await trustScoreDecode(100), ApercuTrustScore.calcule(100));
    });

    test('chaque résultat garde son propre score, dans l’ordre reçu', () async {
      final services = await rechercher([
        serviceTrouveAvecTrustScoreBackend(31),
        serviceTrouveNoteBackend(),
        serviceTrouveNouveauBackend(),
      ]);

      expect(services.map((s) => s.prestataireTrustScore), [
        ApercuTrustScore.calcule(31),
        ApercuTrustScore.calcule(85),
        const ApercuTrustScore.nonCalcule(),
      ]);
    });
  });

  group('recherche : score inconnu ou incohérent, jamais affiché ni inventé', () {
    test('réponse sans détail du matching (serveur d’avant #13) : score inconnu, résultat conservé',
        () async {
      final corps = serviceTrouveNoteBackend()..remove('detailMatching');
      final service = (await rechercher([corps])).single;

      expect(service.prestataireTrustScore, isNull);
      expect(service.titre, 'Réparation de fuite');
    });

    test('détail à null : score inconnu', () async {
      final service = (await rechercher([{...serviceTrouveNoteBackend(), 'detailMatching': null}])).single;

      expect(service.prestataireTrustScore, isNull);
    });

    test('clé « trustScore » absente du détail : inconnu, et non « pas encore de score »', () async {
      final corps = serviceTrouveNoteBackend();
      (corps['detailMatching'] as Map<String, dynamic>).remove('trustScore');
      final service = (await rechercher([corps])).single;

      expect(service.prestataireTrustScore, isNull);
    });

    test('détail qui n’est pas un objet : inconnu, résultat conservé', () async {
      for (final detail in ['85', 85, <Object?>[]]) {
        final service = (await rechercher([{...serviceTrouveNoteBackend(), 'detailMatching': detail}])).single;
        expect(service.prestataireTrustScore, isNull, reason: '$detail');
        expect(service.titre, 'Réparation de fuite');
      }
    });

    test('score hors de [0, 100], décimal ou non numérique : jamais affiché, résultat conservé',
        () async {
      for (final brut in [-1, 101, 85.5, 85.0, '85', true]) {
        expect(await trustScoreDecode(brut), isNull, reason: '$brut');
      }
    });
  });

  group('recherche : pertinence de chaque résultat et ordre du serveur (#17)', () {
    test('chaque résultat porte sa pertinence, décodée à l’identique', () async {
      final services = await rechercher([serviceTrouveNoteBackend(), serviceTrouveNouveauBackend()]);

      expect(services.map((s) => s.pertinence), [pertinenceNote, pertinenceNouveau]);
    });

    test('l’ordre reçu est conservé tel quel : ni par score, ni par distance', () async {
      // Ordre du serveur volontairement différent des deux tris qu'un client serait tenté de
      // refaire : par score → c, a, b ; par distance → b, a, c.
      final services = await rechercher([
        serviceTrouveBackend(id: 'a', scoreMatching: 70.8, distanceKm: 1.25),
        serviceTrouveBackend(id: 'b', scoreMatching: 64.0, distanceKm: 0.5),
        serviceTrouveBackend(id: 'c', scoreMatching: 80.0, distanceKm: 3.0),
      ]);

      expect(services.map((s) => s.id), ['a', 'b', 'c']);
      expect(services.map((s) => s.pertinence?.score), [70.8, 64.0, 80.0]);
    });

    test('pertinence incohérente : le résultat reste à son rang, sans pertinence, les autres intacts', () async {
      final services = await rechercher([
        serviceTrouveNoteBackend(),
        {...serviceTrouveBackend(id: 'casse', scoreMatching: 70.0, distanceKm: 2.0), 'scoreMatching': '70'},
        serviceTrouveNouveauBackend(),
      ]);

      expect(services.map((s) => s.id), [idServiceNote, 'casse', idServiceNouveau]);
      expect(services.map((s) => s.pertinence), [pertinenceNote, null, pertinenceNouveau]);
      expect(services[1].titre, 'Réparation de fuite');
    });

    test('serveur d’avant #13 (ni score ni détail) : aucun résultat n’a de pertinence', () async {
      final services = await rechercher([serviceOffertBackend()]);

      expect(services.single.pertinence, isNull);
      expect(services.single.titre, 'Réparation de fuite');
    });
  });

  group('recherche : échecs typés (socle de #44 et #50)', () {
    test('pas de réseau : NetworkFailure', () async {
      adaptateur.couperReseau('GET', '/services/search');

      await expectLater(
        depot.searchNearby(latitude: 5.35, longitude: -3.98),
        throwsA(isA<NetworkFailure>()),
      );
    });

    test('400 (coordonnées refusées) : ValidationFailure, avec le motif du serveur', () async {
      adaptateur.repondre('GET', '/services/search', statut: 400, corps: {
        'status': 400,
        'message': 'Coordonnées invalides',
        'timestamp': '2026-12-26T10:15:30',
      });

      await expectLater(
        depot.searchNearby(latitude: 95, longitude: -3.98),
        throwsA(isA<ValidationFailure>().having((f) => f.motif, 'motif', 'Coordonnées invalides')),
      );
    });

    test('500 : ServerFailure, jamais l’exception de transport', () async {
      adaptateur.repondre('GET', '/services/search', statut: 500, corps: {'message': 'boom'});

      await expectLater(
        depot.searchNearby(latitude: 5.35, longitude: -3.98),
        throwsA(isA<ServerFailure>()),
      );
    });
  });

  group('publication', () {
    test('POST /services : la réponse ne porte pas de score, inconnu', () async {
      adaptateur.repondre('POST', '/services', statut: 201, corps: serviceOffertBackend());

      final service = await depot.createService(
        categorie: CategorieService.plomberie,
        titre: 'Réparation de fuite',
      );

      expect(service.prestataireTrustScore, isNull);
      expect(service.titre, 'Réparation de fuite');
    });
  });
}
