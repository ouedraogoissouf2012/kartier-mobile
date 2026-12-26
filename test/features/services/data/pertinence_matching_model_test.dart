import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/services/data/models/pertinence_matching_model.dart';
import 'package:kartier_mobile/features/services/domain/entities/pertinence_matching.dart';

import '../fakes/pertinences_exemples.dart';
import '../fakes/reponses_backend_recherche.dart';

/// `detailMatching` de [corps] (copie modifiable).
Map<String, dynamic> _detail(Map<String, dynamic> corps) =>
    Map<String, dynamic>.of(corps['detailMatching'] as Map<String, dynamic>);

/// Métriques de [detail] (copies modifiables).
List<Map<String, dynamic>> _metriques(Map<String, dynamic> detail) => [
      for (final m in detail['metriques'] as List<Object?>) Map<String, dynamic>.of(m! as Map<String, dynamic>),
    ];

/// Décode le score et le détail d'un résultat complet.
PertinenceMatching _decoder(Map<String, dynamic> corps) =>
    PertinenceMatchingModel.depuisJson(score: corps['scoreMatching'], detail: corps['detailMatching']);

/// [serviceTrouveNoteBackend] dont le détail est passé par [modifier].
PertinenceMatching _decoderDetailModifie(void Function(Map<String, dynamic> detail) modifier) {
  final detail = _detail(serviceTrouveNoteBackend());
  modifier(detail);
  return PertinenceMatchingModel.depuisJson(score: 70.8, detail: detail);
}

/// [serviceTrouveNoteBackend] dont la métrique n° [indice] est passée par [modifier].
PertinenceMatching _decoderMetriqueModifiee(int indice, void Function(Map<String, dynamic> metrique) modifier) =>
    _decoderDetailModifie((detail) {
      final metriques = _metriques(detail);
      modifier(metriques[indice]);
      detail['metriques'] = metriques;
    });

final _refuse = throwsA(isA<FormatException>());

void main() {
  group('réponse du serveur (ServiceControllerTest) : décodée à l’identique', () {
    test('prestataire noté : score 70,8, quatre critères mesurés, dans l’ordre du serveur', () {
      expect(_decoder(serviceTrouveNoteBackend()), pertinenceNote);
    });

    test('nouveau prestataire : Trust Score pas encore calculé, critère neutre à 50', () {
      expect(_decoder(serviceTrouveNouveauBackend()), pertinenceNouveau);
    });

    test('nombres entiers acceptés là où le serveur écrit des décimaux (64 pour 64.0)', () {
      final detail = _detail(serviceTrouveNouveauBackend())..['rayonKm'] = 5;
      final metriques = _metriques(detail)..[2]['valeur'] = 100;
      detail['metriques'] = metriques;

      expect(PertinenceMatchingModel.depuisJson(score: 64, detail: detail), pertinenceNouveau);
    });

    test('bornes acceptées : score 0 et 100, valeur 0 et 100, poids 0 et 100', () {
      expect(PertinenceMatchingModel.depuisJson(score: 0, detail: _detail(serviceTrouveNoteBackend())).score, 0);
      expect(PertinenceMatchingModel.depuisJson(score: 100, detail: _detail(serviceTrouveNoteBackend())).score, 100);
      expect(_decoderMetriqueModifiee(0, (m) => m['valeur'] = 0.0).mesures[0].valeur, 0);
      expect(_decoderMetriqueModifiee(0, (m) => m['valeur'] = 100.0).mesures[0].valeur, 100);
      expect(_decoderMetriqueModifiee(0, (m) => m['poids'] = 0).mesures[0].poids, 0);
      expect(_decoderMetriqueModifiee(0, (m) => m['poids'] = 100).mesures[0].poids, 100);
      expect(_decoderDetailModifie((d) => d['trustScore'] = 0).trustScore, 0);
      expect(_decoderDetailModifie((d) => d['trustScore'] = 100).trustScore, 100);
    });

    test('l’ordre des critères est celui du serveur, jamais retrié', () {
      final pertinence = _decoderDetailModifie((detail) {
        detail['metriques'] = _metriques(detail).reversed.toList();
      });

      expect(pertinence.mesures.map((m) => m.critere), [
        CritereMatching.historique,
        CritereMatching.disponibilite,
        CritereMatching.trustScore,
        CritereMatching.distance,
      ]);
    });
  });

  group('critère inconnu (ajouté au serveur depuis cette version) : présenté sans nom, jamais perdu', () {
    Map<String, dynamic> inconnu(String code, {String statut = 'MESUREE'}) =>
        {'code': code, 'poids': 10, 'valeur': 40.0, 'statut': statut};

    test('ses points restent dans l’explication, à sa place', () {
      final pertinence = _decoderDetailModifie((detail) {
        detail['metriques'] = [..._metriques(detail), inconnu('DELAI_REPONSE')];
      });

      expect(pertinence.mesures, hasLength(5));
      expect(
        pertinence.mesures.last,
        const MesureCritereMatching(critere: null, poids: 10, valeur: 40),
      );
    });

    test('il peut être neutre', () {
      final pertinence = _decoderDetailModifie((detail) {
        detail['metriques'] = [inconnu('AVIS_RECENTS', statut: 'NEUTRE'), ..._metriques(detail)];
      });

      expect(pertinence.mesures.first.neutre, isTrue);
      expect(pertinence.mesures.first.critere, isNull);
    });

    test('deux critères inconnus distincts : acceptés ; le même deux fois : refusé', () {
      final deux = _decoderDetailModifie((detail) {
        detail['metriques'] = [..._metriques(detail), inconnu('A'), inconnu('B')];
      });
      expect(deux.mesures, hasLength(6));

      expect(
        () => _decoderDetailModifie((detail) {
          detail['metriques'] = [..._metriques(detail), inconnu('A'), inconnu('A')];
        }),
        _refuse,
      );
    });
  });

  group('score de pertinence : nombre de 0 à 100, sinon refusé', () {
    for (final brut in <Object?>[null, '70.8', true, -0.1, 100.1, double.nan, double.infinity, <Object?>[]]) {
      test('scoreMatching = $brut', () {
        expect(
          () => PertinenceMatchingModel.depuisJson(score: brut, detail: _detail(serviceTrouveNoteBackend())),
          _refuse,
        );
      });
    }
  });

  group('détail : objet complet et cohérent, sinon refusé', () {
    for (final brut in <Object?>[null, '{}', 85, <Object?>[]]) {
      test('detailMatching = $brut', () {
        expect(() => PertinenceMatchingModel.depuisJson(score: 70.8, detail: brut), _refuse);
      });
    }

    final champsRefuses = <String, List<Object?>>{
      'rayonKm': [null, 0, -5.0, '5.0', double.nan, double.infinity],
      'demandesEnCours': [null, -1, 1.0, '1'],
      'collaborations': [null, -1, 2.0, '2'],
      'trustScore': [-1, 101, 85.0, '85', true],
      'metriques': [null, '[]', <Object?>[], <String, Object?>{}],
    };
    for (final MapEntry(key: champ, value: valeurs) in champsRefuses.entries) {
      for (final valeur in valeurs) {
        test('$champ = $valeur', () {
          expect(() => _decoderDetailModifie((detail) => detail[champ] = valeur), _refuse);
        });
      }
      test('$champ absent', () {
        expect(() => _decoderDetailModifie((detail) => detail.remove(champ)), _refuse);
      });
    }
  });

  group('chaque métrique : code, poids, valeur et statut valides, sinon refusé', () {
    final refus = <String, List<Object?>>{
      'code': [null, 12, ''],
      'poids': [null, -1, 101, 35.0, '35'],
      'valeur': [null, -0.1, 100.1, '75.0', double.nan, double.infinity],
      'statut': [null, 'ESTIMEE', 'mesuree', 1],
    };
    for (final MapEntry(key: champ, value: valeurs) in refus.entries) {
      for (final valeur in valeurs) {
        test('$champ = $valeur', () {
          expect(() => _decoderMetriqueModifiee(0, (m) => m[champ] = valeur), _refuse);
        });
      }
    }

    test('métrique supplémentaire au code vide (les quatre connues présentes) : refusée', () {
      expect(
        () => _decoderDetailModifie((detail) => detail['metriques'] = [
              ..._metriques(detail),
              {'code': '', 'poids': 10, 'valeur': 40.0, 'statut': 'MESUREE'},
            ]),
        _refuse,
      );
    });

    test('une métrique qui n’est pas un objet', () {
      expect(
        () => _decoderDetailModifie((detail) => detail['metriques'] = [..._metriques(detail), 'DISTANCE']),
        _refuse,
      );
    });
  });

  group('les quatre critères connus, chacun une fois, sinon refusé', () {
    for (var indice = 0; indice < 4; indice++) {
      test('critère n° ${indice + 1} absent', () {
        expect(
          () => _decoderDetailModifie((detail) => detail['metriques'] = _metriques(detail)..removeAt(indice)),
          _refuse,
        );
      });
    }

    test('un critère connu présent deux fois', () {
      expect(
        () => _decoderDetailModifie((detail) {
          final metriques = _metriques(detail);
          detail['metriques'] = [...metriques, metriques.first];
        }),
        _refuse,
      );
    });
  });

  test('Trust Score absent chez un nouveau prestataire (critère neutre) : refusé, la clé est toujours écrite', () {
    final detail = _detail(serviceTrouveNouveauBackend())..remove('trustScore');

    expect(() => PertinenceMatchingModel.depuisJson(score: 64.0, detail: detail), _refuse);
  });

  group('valeur neutre : seulement pour un Trust Score pas encore calculé', () {
    test('Trust Score calculé mais critère neutre : refusé', () {
      expect(() => _decoderMetriqueModifiee(1, (m) => m['statut'] = 'NEUTRE'), _refuse);
    });

    test('Trust Score non calculé mais critère mesuré : refusé', () {
      expect(() => _decoderDetailModifie((detail) => detail['trustScore'] = null), _refuse);
    });

    for (final indice in [0, 2, 3]) {
      test('critère n° ${indice + 1} (jamais neutre au serveur) déclaré neutre : refusé', () {
        expect(() => _decoderMetriqueModifiee(indice, (m) => m['statut'] = 'NEUTRE'), _refuse);
      });
    }
  });

  group('lireDans : la pertinence d’un résultat, ou rien', () {
    test('résultat de recherche : sa pertinence', () {
      expect(PertinenceMatchingModel.lireDans(serviceTrouveNoteBackend()), pertinenceNote);
    });

    test('service publié (POST /services) : ni score ni détail, aucune pertinence', () {
      expect(PertinenceMatchingModel.lireDans(serviceOffertBackend()), isNull);
    });

    test('incohérente : aucune pertinence (jamais une explication fausse), sans lever', () {
      expect(PertinenceMatchingModel.lireDans({...serviceTrouveNoteBackend(), 'scoreMatching': 120}), isNull);
      expect(PertinenceMatchingModel.lireDans({...serviceTrouveNoteBackend()}..remove('detailMatching')), isNull);
      expect(PertinenceMatchingModel.lireDans({...serviceTrouveNoteBackend()}..remove('scoreMatching')), isNull);
    });
  });
}
