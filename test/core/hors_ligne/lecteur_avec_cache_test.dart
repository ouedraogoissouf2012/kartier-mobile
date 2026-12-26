import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/hors_ligne/lecteur_avec_cache.dart';
import 'package:kartier_mobile/core/hors_ligne/lecture.dart';

import '../../helpers/cache_lectures_memoire.dart';
import '../../helpers/erreurs_reseau.dart';

/// Décodeur strict d'une liste de titres : lève sur toute autre forme, comme les vrais décodeurs.
List<String> _titres(Object? json) => [for (final e in json as List) (e as Map<String, dynamic>)['titre'] as String];

void main() {
  late CacheLecturesMemoire cache;
  late LecteurAvecCache lecteur;

  setUp(() {
    cache = CacheLecturesMemoire(maintenant: () => DateTime.utc(2026, 12, 26, 15, 30));
    lecteur = LecteurAvecCache(cache);
  });

  Future<Lecture<List<String>>> lire(Future<Object?> Function() serveur) =>
      lecteur.lire(cle: 'demandes.mes', serveur: serveur, decoder: _titres);

  group('serveur joignable', () {
    test('rend les données du serveur et les enregistre telles que reçues, datées de maintenant', () async {
      final lecture = await lire(() async => [
            {'titre': 'Fuite'},
            {'titre': 'Prise'},
          ]);

      expect(lecture.donnees, ['Fuite', 'Prise']);
      expect(lecture.provenance, const DuServeur());
      expect(lecture.depuisLeCache, isFalse);
      expect(cache.entrees['demandes.mes']!.json, [
        {'titre': 'Fuite'},
        {'titre': 'Prise'},
      ]);
      expect(cache.entrees['demandes.mes']!.enregistreLe, DateTime.utc(2026, 12, 26, 15, 30));
    });

    test('une liste vide du serveur remplace la copie : rien de périmé ne réapparaît hors ligne', () async {
      cache.deposer('demandes.mes', [
        {'titre': 'Ancienne'},
      ]);

      final lecture = await lire(() async => <Object?>[]);

      expect(lecture.donnees, isEmpty);
      expect(cache.entrees['demandes.mes']!.json, isEmpty);
    });

    test('copie impossible à écrire (disque plein…) : la lecture réussit quand même', () async {
      cache.erreurEcriture = StateError('disque plein');

      final lecture = await lire(() async => [
            {'titre': 'Fuite'},
          ]);

      expect(lecture.donnees, ['Fuite']);
      expect(lecture.provenance, const DuServeur());
    });
  });

  group('serveur injoignable', () {
    test('hors ligne avec une copie : la copie, avec sa date et la cause « hors ligne »', () async {
      cache.deposer('demandes.mes', [
        {'titre': 'Fuite'},
      ], le: DateTime.utc(2026, 12, 25, 9));

      final lecture = await lire(() async => throw erreurHorsLigne());

      expect(lecture.donnees, ['Fuite']);
      expect(lecture.provenance,
          DuCache(enregistreLe: DateTime.utc(2026, 12, 25, 9), cause: CauseIndisponibilite.horsLigne));
      expect(lecture.depuisLeCache, isTrue);
      expect(cache.ecritures, isEmpty, reason: 'la copie n’est pas réécrite (sa date doit rester celle du serveur)');
    });

    test('hors ligne sans copie : NetworkFailure, pour que l’écran l’explique', () async {
      await expectLater(lire(() async => throw erreurHorsLigne()), throwsA(isA<NetworkFailure>()));
    });

    test('erreur serveur (500) avec une copie : la copie, cause « serveur indisponible »', () async {
      cache.deposer('demandes.mes', [
        {'titre': 'Fuite'},
      ]);

      final lecture = await lire(() async => throw erreurHttp(500, chemin: '/demandes/mes-demandes'));

      expect(lecture.provenance,
          DuCache(enregistreLe: instantCopieDeTest, cause: CauseIndisponibilite.serveurIndisponible));
    });

    test('Failure déjà convertie par le dépôt (NetworkFailure) : même repli', () async {
      cache.deposer('demandes.mes', [
        {'titre': 'Fuite'},
      ]);

      final lecture = await lire(() async => throw const NetworkFailure());

      expect(lecture.donnees, ['Fuite']);
      expect((lecture.provenance as DuCache).cause, CauseIndisponibilite.horsLigne);
    });

    for (final (statut, type) in [
      (401, UnauthorizedFailure),
      (403, ForbiddenFailure),
      (404, NotFoundFailure),
      (400, ValidationFailure),
    ]) {
      test('$statut : pas de repli sur la copie (refus du serveur, pas une panne) : $type', () async {
        cache.deposer('demandes.mes', [
          {'titre': 'Fuite'},
        ]);

        await expectLater(
          lire(() async => throw erreurHttp(statut)),
          throwsA(predicate((e) => e.runtimeType == type)),
        );
      });
    }

    test('copie illisible (format changé) : effacée, et l’échec d’origine est rendu', () async {
      cache.deposer('demandes.mes', {'pas': 'une liste'});

      await expectLater(lire(() async => throw erreurHorsLigne()), throwsA(isA<NetworkFailure>()));
      expect(cache.entrees, isNot(contains('demandes.mes')));
    });

    test('copie impossible à lire (coffre indisponible) : l’échec d’origine est rendu', () async {
      cache.erreurLecture = StateError('coffre indisponible');

      await expectLater(lire(() async => throw erreurHorsLigne()), throwsA(isA<NetworkFailure>()));
    });
  });

  group('réponse inexploitable du serveur (portail captif, contrat changé)', () {
    test('avec une copie : la copie, cause « serveur indisponible », et la copie n’est pas écrasée', () async {
      cache.deposer('demandes.mes', [
        {'titre': 'Fuite'},
      ]);

      final lecture = await lire(() async => '<html>Portail Wi-Fi</html>');

      expect(lecture.donnees, ['Fuite']);
      expect((lecture.provenance as DuCache).cause, CauseIndisponibilite.serveurIndisponible);
      expect(cache.ecritures, isEmpty);
    });

    test('sans copie : l’erreur de décodage d’origine est propagée (anomalie à signaler)', () async {
      await expectLater(lire(() async => '<html>Portail Wi-Fi</html>'), throwsA(isA<TypeError>()));
      expect(cache.ecritures, isEmpty, reason: 'une réponse indécodable n’est jamais enregistrée');
    });
  });

  group('provenanceCombinee', () {
    final hier = DuCache(enregistreLe: DateTime.utc(2026, 12, 25), cause: CauseIndisponibilite.horsLigne);
    final ceMatin = DuCache(enregistreLe: DateTime.utc(2026, 12, 26, 8), cause: CauseIndisponibilite.horsLigne);

    test('tout vient du serveur : DuServeur', () {
      expect(provenanceCombinee([const DuServeur(), const DuServeur()]), const DuServeur());
      expect(provenanceCombinee(const []), const DuServeur());
    });

    test('une seule copie suffit à rendre l’écran hors ligne', () {
      expect(provenanceCombinee([const DuServeur(), ceMatin]), ceMatin);
    });

    test('plusieurs copies : la plus ancienne, quel que soit l’ordre', () {
      expect(provenanceCombinee([ceMatin, hier]), hier);
      expect(provenanceCombinee([hier, ceMatin]), hier);
    });
  });
}
