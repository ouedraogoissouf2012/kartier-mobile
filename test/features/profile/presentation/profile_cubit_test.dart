import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/cause_echec_chargement.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/hors_ligne/lecture.dart';
import 'package:kartier_mobile/features/profile/presentation/viewmodels/profile_cubit.dart';

import '../../../helpers/etats_emis.dart';
import '../fakes/fake_profile_repository.dart';

/// Résume un état en texte : `ProfileLoaded` compare son profil par identifiant seulement.
String _resume(ProfileState etat) => switch (etat) {
      ProfileLoaded(:final profile, :final stats) =>
        'chargé ${profile.id} ${profile.nom} stats:${stats?.totalDemandes}',
      ProfileLoadError(:final cause) => 'échec ${cause.name}',
      ProfileError(:final message) => 'erreur $message',
      ProfileLoading() => 'chargement',
      _ => etat.runtimeType.toString(),
    };

class _ObservateurErreurs extends BlocObserver {
  final List<Object> erreurs = [];

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    erreurs.add(error);
    super.onError(bloc, error, stackTrace);
  }
}

void main() {
  late FakeProfileRepository depot;
  late ProfileCubit cubit;

  setUp(() {
    depot = FakeProfileRepository();
    cubit = ProfileCubit(depot);
  });

  tearDown(() => cubit.close());

  Future<List<String>> resumesPendant(Future<void> Function() action) async =>
      (await etatsEmisPendant(cubit, action)).map(_resume).toList();

  /// Cubit observé : l'observateur des blocs est capturé à la construction du cubit.
  ProfileCubit cubitObserve(_ObservateurErreurs observateur) {
    final precedent = Bloc.observer;
    Bloc.observer = observateur;
    addTearDown(() => Bloc.observer = precedent);
    final observe = ProfileCubit(depot);
    addTearDown(observe.close);
    return observe;
  }

  /// Ferme [observe] pendant [lecture], puis laisse la lecture aboutir. Émettre après fermeture
  /// lève un StateError signalé à l'observateur : il ne doit y avoir ni exception, ni rapport.
  Future<void> fermerPendant(
    ProfileCubit observe,
    _ObservateurErreurs observateur,
    Future<void> Function() lecture,
  ) async {
    depot.lectureRetenue = Completer<void>();
    final chargement = lecture();
    await observe.close();

    depot.lectureRetenue!.complete();
    await chargement;

    expect(observe.state, isA<ProfileLoading>());
    expect(observateur.erreurs, isEmpty);
  }

  group('loadProfile (profil public)', () {
    test('succès : chargement puis profil, sans statistiques', () async {
      expect(await resumesPendant(() => cubit.loadProfile('p-1')),
          ['chargement', 'chargé p-1 Awa Koné stats:null']);
      expect(depot.profilsLus, ['p-1']);
    });

    final cas = <String, (Object, CauseEchecChargement)>{
      'hors ligne': (const NetworkFailure(), CauseEchecChargement.horsLigne),
      '404': (const NotFoundFailure('absent'), CauseEchecChargement.introuvable),
      'erreur serveur': (const ServerFailure('Réponse HTTP 500'), CauseEchecChargement.inconnue),
    };
    for (final MapEntry(key: description, value: (erreur, cause)) in cas.entries) {
      test('$description : échec typé ${cause.name}', () async {
        depot.erreurLecture = erreur;

        expect(await resumesPendant(() => cubit.loadProfile('p-1')),
            ['chargement', 'échec ${cause.name}']);
      });
    }

    test('l’échec de chargement reste une ProfileError (compatibilité des écrans existants)',
        () async {
      depot.erreurLecture = const NetworkFailure();

      await cubit.loadProfile('p-1');

      expect(cubit.state, isA<ProfileError>());
      expect((cubit.state as ProfileError).message, 'Impossible de charger le profil');
    });

    test('réponse inattendue (TypeError d’un corps non JSON) : échec présentable, signalé',
        () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);
      final bug = TypeError();
      depot.erreurLecture = bug;

      await observe.loadProfile('p-1');

      expect(_resume(observe.state), 'échec inconnue');
      expect(observateur.erreurs, [bug]);
    });

    test('nouvelle tentative après un échec : le profil s’affiche', () async {
      depot.erreurLecture = const NetworkFailure();
      await cubit.loadProfile('p-1');
      depot.erreurLecture = null;

      expect(await resumesPendant(() => cubit.loadProfile('p-1')),
          ['chargement', 'chargé p-1 Awa Koné stats:null']);
    });

    test('page fermée pendant le chargement : aucune émission, aucune erreur signalée', () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);

      await fermerPendant(observe, observateur, () => observe.loadProfile('p-1'));
    });

    test('page fermée pendant un chargement qui échoue : aucune émission, aucune erreur signalée',
        () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);
      depot.erreurLecture = const NetworkFailure();

      await fermerPendant(observe, observateur, () => observe.loadProfile('p-1'));
    });
  });

  group('loadMyProfile (mon profil)', () {
    test('succès : profil et statistiques', () async {
      expect(await resumesPendant(cubit.loadMyProfile),
          ['chargement', 'chargé p-1 Awa Koné stats:12']);
      expect(depot.nbLecturesMonProfil, 1);
    });

    test('hors ligne : échec typé', () async {
      depot.erreurLecture = const NetworkFailure();

      expect(await resumesPendant(cubit.loadMyProfile), ['chargement', 'échec horsLigne']);
    });

    test('copie locale (#15) : la provenance la plus ancienne des deux lectures', () async {
      final hier = DuCache(enregistreLe: DateTime.utc(2026, 12, 25), cause: CauseIndisponibilite.horsLigne);
      final ceMatin = DuCache(enregistreLe: DateTime.utc(2026, 12, 26, 8), cause: CauseIndisponibilite.horsLigne);
      depot
        ..provenanceProfil = ceMatin
        ..provenanceStats = hier;

      await cubit.loadMyProfile();

      expect((cubit.state as ProfileLoaded).provenance, hier);
    });

    test('tout vient du serveur : provenance serveur', () async {
      await cubit.loadMyProfile();

      expect((cubit.state as ProfileLoaded).provenance, const DuServeur());
    });

    test('deux états chargés de provenances différentes ne sont pas égaux (l’écran se redessine)', () {
      final copie = DuCache(enregistreLe: DateTime.utc(2026, 12, 25), cause: CauseIndisponibilite.horsLigne);

      expect(ProfileLoaded(profilDeTest()), isNot(ProfileLoaded(profilDeTest(), provenance: copie)));
    });

    test('statistiques en erreur : échec typé (le profil ne s’affiche pas à moitié)', () async {
      depot.erreurStats = const ServerFailure('Réponse HTTP 500');

      expect(await resumesPendant(cubit.loadMyProfile), ['chargement', 'échec inconnue']);
    });

    test('page fermée pendant le chargement : aucune émission, aucune erreur signalée', () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);

      await fermerPendant(observe, observateur, observe.loadMyProfile);
    });
  });
}
