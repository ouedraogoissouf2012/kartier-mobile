import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/services/domain/entities/position_appareil.dart';
import 'package:kartier_mobile/features/services/domain/entities/service_offert.dart';
import 'package:kartier_mobile/features/services/domain/services/localisation_appareil.dart';
import 'package:kartier_mobile/features/services/domain/usecases/search_services_usecase.dart';
import 'package:kartier_mobile/features/services/presentation/viewmodels/search_cubit.dart';

import '../../../helpers/etats_emis.dart';
import '../fakes/fake_localisation_appareil.dart';
import '../fakes/fake_service_repository.dart';
import '../fakes/pertinences_exemples.dart';

/// Relève les erreurs signalées par les cubits (anomalies), pour distinguer un échec attendu
/// (Failure, refus de localisation) d'une anomalie.
class _ObservateurErreurs extends BlocObserver {
  final List<Object> erreurs = [];

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    erreurs.add(error);
    super.onError(bloc, error, stackTrace);
  }
}

void main() {
  late FakeServiceRepository depot;
  late FakeLocalisationAppareil localisation;
  late _ObservateurErreurs observateur;
  late BlocObserver observateurDOrigine;
  late SearchCubit cubit;

  // Trois résultats dans l'ordre du serveur : ni celui des scores, ni celui des distances.
  final a = serviceTrouve('a', pertinence: pertinenceNote, distanceKm: 1.25);
  final b = serviceTrouve('b', pertinence: pertinenceNouveau, distanceKm: 0.5);
  final c = serviceTrouve('c', distanceKm: 3);

  setUp(() {
    observateurDOrigine = Bloc.observer;
    observateur = _ObservateurErreurs();
    Bloc.observer = observateur; // capturé à la construction du cubit
    depot = FakeServiceRepository();
    localisation = FakeLocalisationAppareil();
    cubit = SearchCubit(SearchServicesUseCase(depot), localisation);
  });

  tearDown(() async {
    await cubit.close();
    Bloc.observer = observateurDOrigine;
  });

  group('recherche autour de la position', () {
    test('états exacts : localisation, puis les résultats dans l’ordre du serveur', () async {
      final resultats = [a, b, c];
      depot.repondre(resultats);

      final etats = await etatsEmisPendant(cubit, () => cubit.locateAndSearch());

      expect(etats, [SearchLocating(), SearchSuccess(services: resultats, position: positionCocody)]);
      final succes = etats.last as SearchSuccess;
      expect(succes.services.map((s) => s.id), ['a', 'b', 'c']);
      expect(identical(succes.services[0], a) && identical(succes.services[2], c), isTrue);
    });

    test('la recherche part de la position obtenue, dans le rayon par défaut (5 km)', () async {
      depot.repondre([a]);

      await cubit.locateAndSearch(categorie: CategorieService.plomberie);

      expect(depot.recherches.single.toString(), '(5.3484, -4.0305, 5.0 km, plomberie)');
      expect((cubit.state as SearchSuccess).categorieFiltre, CategorieService.plomberie);
    });

    for (final motif in MotifEchecLocalisation.values) {
      test('position impossible (${motif.name}) : message dédié, aucune recherche, aucune anomalie', () async {
        localisation.echouer(EchecLocalisation(motif));

        final etats = await etatsEmisPendant(cubit, () => cubit.locateAndSearch());

        expect(etats, [SearchLocating(), SearchError(SearchCubit.messagePositionIndisponible)]);
        expect(depot.recherches, isEmpty);
        expect(observateur.erreurs, isEmpty);
      });
    }

    test('erreur imprévue de la localisation : même message, et signalée comme anomalie', () async {
      final panne = StateError('greffon');
      localisation.echouer(panne);

      final etats = await etatsEmisPendant(cubit, () => cubit.locateAndSearch());

      expect(etats, [SearchLocating(), SearchError(SearchCubit.messagePositionIndisponible)]);
      expect(observateur.erreurs, [panne]);
    });
  });

  group('échec de la recherche', () {
    for (final echec in <Failure>[const NetworkFailure(), const ServerFailure('Réponse HTTP 500'), const ValidationFailure()]) {
      test('${echec.runtimeType} : message d’échec, échec attendu (pas une anomalie)', () async {
        depot.echouer(echec);

        final etats = await etatsEmisPendant(cubit, () => cubit.locateAndSearch());

        expect(etats, [SearchLocating(), SearchError(SearchCubit.messageEchecRecherche)]);
        expect(observateur.erreurs, isEmpty);
      });
    }

    test('erreur imprévue (réponse illisible) : message d’échec, et signalée comme anomalie', () async {
      final illisible = TypeError();
      depot.echouer(illisible);

      final etats = await etatsEmisPendant(cubit, () => cubit.locateAndSearch());

      expect(etats, [SearchLocating(), SearchError(SearchCubit.messageEchecRecherche)]);
      expect(observateur.erreurs, [illisible]);
    });
  });

  group('filtre par catégorie', () {
    test('relance la recherche à la même position (sans relocaliser), ordre du serveur conservé', () async {
      depot
        ..repondre([a, b])
        ..repondre([c, b, a]);
      await cubit.locateAndSearch();

      final etats = await etatsEmisPendant(cubit, () => cubit.filterByCategorie(CategorieService.jardinage));

      expect(etats, [
        SearchLoading(positionCocody),
        SearchSuccess(services: [c, b, a], position: positionCocody, categorieFiltre: CategorieService.jardinage),
      ]);
      expect(localisation.demandes, 1);
      expect(depot.recherches.last.categorie, CategorieService.jardinage);
    });

    test('sans résultats affichés (localisation en cours, erreur) : sans effet', () async {
      final etats = await etatsEmisPendant(cubit, () => cubit.filterByCategorie(CategorieService.jardinage));

      expect(etats, isEmpty);
      expect(depot.recherches, isEmpty);
    });
  });

  group('la dernière recherche lancée l’emporte : une réponse tardive n’écrase jamais une plus récente', () {
    test('filtre lent, puis « Ma position » plus rapide : les résultats de « Ma position » restent', () async {
      depot.repondre([a]);
      await cubit.locateAndSearch();
      final filtreLent = depot.retenir();
      depot.repondre([b]);

      final etats = await etatsEmisPendant(cubit, () async {
        final filtre = cubit.filterByCategorie(CategorieService.menage);
        await cubit.locateAndSearch();
        filtreLent.complete([c]);
        await filtre;
      });

      expect(etats, [
        SearchLoading(positionCocody),
        SearchLocating(),
        SearchSuccess(services: [b], position: positionCocody),
      ]);
    });

    test('échec tardif d’une recherche dépassée : ignoré', () async {
      depot.repondre([a]);
      await cubit.locateAndSearch();
      final filtreLent = depot.retenir();
      depot.repondre([b]);

      final filtre = cubit.filterByCategorie(CategorieService.menage);
      await cubit.locateAndSearch();
      filtreLent.completeError(const NetworkFailure());
      await filtre;

      expect(cubit.state, SearchSuccess(services: [b], position: positionCocody));
    });

    test('position tardive d’une localisation dépassée : aucune recherche pour elle', () async {
      final positionLente = localisation.retenir();
      depot.repondre([a]);

      final premiere = cubit.locateAndSearch();
      await cubit.locateAndSearch();
      positionLente.complete(const PositionAppareil(latitude: 0, longitude: 0));
      await premiere;

      expect(depot.recherches, hasLength(1));
      expect(cubit.state, SearchSuccess(services: [a], position: positionCocody));
    });

    test('refus tardif d’une localisation dépassée : ignoré', () async {
      final positionLente = localisation.retenir();
      depot.repondre([a]);

      final premiere = cubit.locateAndSearch();
      await cubit.locateAndSearch();
      positionLente.completeError(const EchecLocalisation(MotifEchecLocalisation.indisponible));
      await premiere;

      expect(cubit.state, SearchSuccess(services: [a], position: positionCocody));
    });
  });

  group('page fermée pendant le chargement', () {
    test('résultats arrivés après la fermeture : ni état, ni erreur', () async {
      final lente = depot.retenir();
      final recherche = cubit.locateAndSearch();
      await Future<void>.delayed(Duration.zero);

      await cubit.close();
      lente.complete([a]);
      await recherche;

      expect(cubit.state, SearchLocating());
      expect(observateur.erreurs, isEmpty);
    });

    test('échec arrivé après la fermeture : ni état, ni erreur', () async {
      final lente = depot.retenir();
      final recherche = cubit.locateAndSearch();
      await Future<void>.delayed(Duration.zero);

      await cubit.close();
      lente.completeError(const NetworkFailure());
      await recherche;

      expect(cubit.state, SearchLocating());
      expect(observateur.erreurs, isEmpty);
    });

    test('position arrivée après la fermeture : ni recherche, ni état', () async {
      final positionLente = localisation.retenir();
      final recherche = cubit.locateAndSearch();

      await cubit.close();
      positionLente.complete(positionCocody);
      await recherche;

      expect(depot.recherches, isEmpty);
      expect(observateur.erreurs, isEmpty);
    });

    test('refus de position arrivé après la fermeture : ni état, ni erreur', () async {
      final positionLente = localisation.retenir();
      final recherche = cubit.locateAndSearch();

      await cubit.close();
      positionLente.completeError(const EchecLocalisation(MotifEchecLocalisation.permissionRefusee));
      await recherche;

      expect(cubit.state, SearchLocating());
      expect(observateur.erreurs, isEmpty);
    });
  });

  group('égalité des états', () {
    test('deux réponses de même longueur mais de contenu différent sont deux états distincts', () {
      expect(
        SearchSuccess(services: [a, b], position: positionCocody),
        isNot(SearchSuccess(services: [b, a], position: positionCocody)),
      );
      expect(
        SearchSuccess(services: [a, b], position: positionCocody),
        SearchSuccess(services: [a, b], position: positionCocody),
      );
    });
  });
}
