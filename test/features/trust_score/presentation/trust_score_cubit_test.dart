import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/cause_echec_chargement.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/trust_score/presentation/viewmodels/trust_score_cubit.dart';

import '../../../helpers/etats_emis.dart';
import '../fakes/fake_trust_score_repository.dart';
import '../fakes/trust_scores_exemples.dart';

/// Relève les erreurs signalées par les cubits (BlocObserver.onError).
class _ObservateurErreurs extends BlocObserver {
  final List<Object> erreurs = [];

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    erreurs.add(error);
    super.onError(bloc, error, stackTrace);
  }
}

void main() {
  late FakeTrustScoreRepository depot;
  late TrustScoreCubit cubit;

  setUp(() {
    depot = FakeTrustScoreRepository();
    cubit = TrustScoreCubit(depot);
  });

  tearDown(() => cubit.close());

  test('état initial : rien n’est chargé', () {
    expect(cubit.state, const TrustScoreInitial());
  });

  group('charger', () {
    test('succès : chargement puis score, pour le prestataire demandé', () async {
      final etats = await etatsEmisPendant(cubit, () => cubit.charger('p-1'));

      expect(etats, [const TrustScoreLoading(), TrustScoreLoaded(trustScoreCalcule())]);
      expect(depot.appels, ['p-1']);
    });

    test('nouveau prestataire : le score non calculé est un succès, pas une erreur', () async {
      depot.reponse = trustScoreNonCalcule();

      final etats = await etatsEmisPendant(cubit, () => cubit.charger('p-2'));

      expect(etats.last, TrustScoreLoaded(trustScoreNonCalcule()));
    });

    final cas = <String, (Object, CauseEchecChargement)>{
      'hors ligne': (const NetworkFailure(), CauseEchecChargement.horsLigne),
      'compte non prestataire (404)': (const NotFoundFailure('absent'), CauseEchecChargement.introuvable),
      'erreur serveur': (const ServerFailure('Réponse HTTP 500'), CauseEchecChargement.inconnue),
    };
    for (final MapEntry(key: description, value: (erreur, cause)) in cas.entries) {
      test('$description : chargement puis échec typé', () async {
        depot.erreur = erreur;

        final etats = await etatsEmisPendant(cubit, () => cubit.charger('p-1'));

        expect(etats, [const TrustScoreLoading(), TrustScoreError(cause)]);
      });
    }

    /// Cubit observé : l'observateur des blocs est capturé à la construction du cubit.
    TrustScoreCubit cubitObserve(_ObservateurErreurs observateur) {
      final precedent = Bloc.observer;
      Bloc.observer = observateur;
      addTearDown(() => Bloc.observer = precedent);
      final observe = TrustScoreCubit(depot);
      addTearDown(observe.close);
      return observe;
    }

    test('erreur inattendue (pas une Failure) : échec présentable ET signalée, jamais avalée',
        () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);
      final bug = StateError('bug');
      depot.erreur = bug;

      final etats = await etatsEmisPendant(observe, () => observe.charger('p-1'));

      expect(etats.last, const TrustScoreError(CauseEchecChargement.inconnue));
      expect(observateur.erreurs, [bug]);
    });

    test('Failure attendue : pas signalée comme une anomalie', () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);
      depot.erreur = const NetworkFailure();

      await observe.charger('p-1');

      expect(observe.state, const TrustScoreError(CauseEchecChargement.horsLigne));
      expect(observateur.erreurs, isEmpty);
    });

    test('second appel pendant un chargement : ignoré (une seule requête)', () async {
      depot.lectureRetenue = Completer<void>();
      final premier = cubit.charger('p-1');
      final second = cubit.charger('p-1');

      depot.lectureRetenue!.complete();
      await Future.wait([premier, second]);

      expect(depot.appels, ['p-1']);
      expect(cubit.state, TrustScoreLoaded(trustScoreCalcule()));
    });

    // Émettre après fermeture lève un StateError (signalé à l'observateur) : la fermeture en cours
    // de lecture ne doit produire ni exception, ni rapport d'erreur parasite.
    test('page fermée pendant le chargement : aucune émission, aucune erreur signalée', () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);
      depot.lectureRetenue = Completer<void>();
      final chargement = observe.charger('p-1');
      await observe.close();

      depot.lectureRetenue!.complete();
      await chargement;

      expect(observe.state, const TrustScoreLoading());
      expect(observateur.erreurs, isEmpty);
    });

    test('page fermée pendant un chargement qui échoue : aucune émission, aucune erreur signalée',
        () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);
      depot
        ..lectureRetenue = Completer<void>()
        ..erreur = const NetworkFailure();
      final chargement = observe.charger('p-1');
      await observe.close();

      depot.lectureRetenue!.complete();
      await chargement;

      expect(observe.state, const TrustScoreLoading());
      expect(observateur.erreurs, isEmpty);
    });
  });

  group('recharger', () {
    test('après un échec : nouvelle tentative pour le même prestataire', () async {
      depot.erreur = const NetworkFailure();
      await cubit.charger('p-1');
      depot.erreur = null;

      final etats = await etatsEmisPendant(cubit, cubit.recharger);

      expect(etats, [const TrustScoreLoading(), TrustScoreLoaded(trustScoreCalcule())]);
      expect(depot.appels, ['p-1', 'p-1']);
    });

    test('avant tout chargement : ne fait rien', () async {
      final etats = await etatsEmisPendant(cubit, cubit.recharger);

      expect(etats, isEmpty);
      expect(depot.appels, isEmpty);
    });
  });
}
