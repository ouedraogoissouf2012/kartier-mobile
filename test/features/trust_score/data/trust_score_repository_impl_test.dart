import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/trust_score/data/datasources/trust_score_remote_datasource.dart';
import 'package:kartier_mobile/features/trust_score/data/repositories/trust_score_repository_impl.dart';
import 'package:kartier_mobile/features/trust_score/domain/entities/trust_score.dart';

import '../../../helpers/fake_http_client_adapter.dart';
import '../fakes/reponses_backend_trust_score.dart';
import '../fakes/trust_scores_exemples.dart';

const _chemin = '/prestataires/$idPrestataireNote/trust-score';

void main() {
  late FakeHttpClientAdapter adaptateur;
  late TrustScoreRepositoryImpl depot;

  setUp(() {
    adaptateur = FakeHttpClientAdapter();
    depot = TrustScoreRepositoryImpl(TrustScoreRemoteDatasource(dioDeTest(adaptateur)));
  });

  /// Programme un corps 200 et lit le Trust Score du prestataire noté.
  Future<TrustScore> lire(Object? corps) {
    adaptateur.repondre('GET', _chemin, corps: corps);
    return depot.getTrustScore(idPrestataireNote);
  }

  /// Corps calculé dont la métrique d'indice [indice] est remplacée par [metrique].
  Map<String, dynamic> avecMetrique(int indice, Map<String, dynamic> metrique) {
    final corps = trustScoreCalculeBackend();
    final metriques = List<Map<String, dynamic>>.of(corps['metriques'] as List<Map<String, dynamic>>);
    metriques[indice] = metrique;
    return {...corps, 'metriques': metriques};
  }

  group('lecture', () {
    test('GET /prestataires/{id}/trust-score : score calculé décodé à l’identique', () async {
      final score = await lire(trustScoreCalculeBackend());

      expect(adaptateur.requetes.single.method, 'GET');
      expect(adaptateur.requetes.single.path, _chemin);
      expect(score, trustScoreCalcule());
      expect(score.compteVerifie, isTrue);
    });

    test('nouveau prestataire : pas de score, couverture nulle, observations conservées', () async {
      adaptateur.repondre(
        'GET',
        '/prestataires/$idPrestataireNouveau/trust-score',
        corps: trustScoreNonCalculeBackend(),
      );

      final score = await depot.getTrustScore(idPrestataireNouveau);

      expect(score, trustScoreNonCalcule());
      expect(score.score, isNull);
      expect(score.facteur(CritereTrustScore.completion)?.observations, 1);
    });

    test('valeurs écrites sans décimale (100, 0) : acceptées comme nombres', () async {
      final score = await lire(avecMetrique(
        3,
        metriqueBackend('VERIFICATION', 15, 'DISPONIBLE', valeur: 100, observations: 1),
      ));

      expect(score.facteur(CritereTrustScore.verification)?.valeur, 100);
      expect(score.compteVerifie, isTrue);
    });

    test('critère inconnu (ajout futur du serveur) : ignoré, le reste du score est lu', () async {
      final corps = trustScoreCalculeBackend();
      final metriques = [
        ...corps['metriques'] as List<Map<String, dynamic>>,
        metriqueBackend('ANCIENNETE', 10, 'DISPONIBLE', valeur: 50.0, observations: 12),
      ];

      final score = await lire({...corps, 'metriques': metriques});

      expect(score.facteurs.map((f) => f.critere), CritereTrustScore.values);
      expect(score.score, 85);
    });
  });

  group('échecs typés (#30) : jamais une DioException ni le texte du serveur', () {
    test('404 (compte inconnu ou non prestataire) : NotFoundFailure', () async {
      adaptateur.repondre('GET', _chemin, statut: 404, corps: trustScoreIntrouvableBackend);

      await expectLater(depot.getTrustScore(idPrestataireNote), throwsA(isA<NotFoundFailure>()));
    });

    test('hors ligne : NetworkFailure', () async {
      adaptateur.couperReseau('GET', _chemin);

      await expectLater(depot.getTrustScore(idPrestataireNote), throwsA(isA<NetworkFailure>()));
    });

    test('500 : ServerFailure', () async {
      adaptateur.repondre('GET', _chemin,
          statut: 500, corps: {'status': 500, 'message': 'Une erreur interne est survenue'});

      await expectLater(depot.getTrustScore(idPrestataireNote), throwsA(isA<ServerFailure>()));
    });
  });

  group('corps incohérent ou inattendu : ServerFailure, jamais un score inventé', () {
    final cas = <String, Object? Function()>{
      'corps qui n’est pas un objet (page HTML d’un portail captif)': () => '<html>Wi-Fi</html>',
      'liste au lieu d’un objet': () => <Object>[],
      'statut inconnu': () => {...trustScoreCalculeBackend(), 'statut': 'ESTIME'},
      'CALCULE sans score': () => {...trustScoreCalculeBackend(), 'score': null},
      'NON_CALCULE avec un score': () => {...trustScoreNonCalculeBackend(), 'score': 40},
      'score au-delà de 100': () => {...trustScoreCalculeBackend(), 'score': 120},
      'score négatif': () => {...trustScoreCalculeBackend(), 'score': -1},
      'score décimal': () => {...trustScoreCalculeBackend(), 'score': 84.8},
      'couverture absente': () => Map.of(trustScoreCalculeBackend())..remove('couverture'),
      'couverture au-delà de 100': () => {...trustScoreCalculeBackend(), 'couverture': 140},
      'métriques absentes': () => Map.of(trustScoreCalculeBackend())..remove('metriques'),
      'métrique qui n’est pas un objet': () => {
            ...trustScoreCalculeBackend(),
            'metriques': ['NOTE'],
          },
      'métrique au statut inconnu': () =>
          avecMetrique(0, metriqueBackend('NOTE', 30, 'ESTIMEE', valeur: 50.0, observations: 4)),
      'métrique DISPONIBLE sans valeur': () =>
          avecMetrique(0, metriqueBackend('NOTE', 30, 'DISPONIBLE', observations: 4)),
      'valeur au-delà de 100': () =>
          avecMetrique(0, metriqueBackend('NOTE', 30, 'DISPONIBLE', valeur: 100.1, observations: 4)),
      'valeur négative': () =>
          avecMetrique(1, metriqueBackend('COMPLETION', 25, 'DISPONIBLE', valeur: -0.1, observations: 5)),
      'poids absent': () => avecMetrique(0, {
            'code': 'NOTE',
            'statut': 'DISPONIBLE',
            'valeur': 81.3,
            'observations': 4,
          }),
      'observations négatives': () =>
          avecMetrique(4, metriqueBackend('LITIGES', 15, 'INSUFFISANT', observations: -2)),
      'même critère deux fois': () => {
            ...trustScoreCalculeBackend(),
            'metriques': [
              ...trustScoreCalculeBackend()['metriques'] as List<Map<String, dynamic>>,
              metriqueBackend('NOTE', 30, 'DISPONIBLE', valeur: 10.0, observations: 9),
            ],
          },
    };

    for (final MapEntry(key: description, value: corps) in cas.entries) {
      test(description, () async {
        adaptateur.repondre('GET', _chemin, corps: corps());

        await expectLater(depot.getTrustScore(idPrestataireNote), throwsA(isA<ServerFailure>()));
      });
    }
  });
}
