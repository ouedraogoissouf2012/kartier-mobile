import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/cause_echec_chargement.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/notifications/presentation/viewmodels/notifications_cubit.dart';

import '../../../helpers/etats_emis.dart';
import '../fakes/fake_notification_repository.dart';
import '../fakes/notifications_exemples.dart';

/// Résume un état : identifiants dans l'ordre, « * » pour une non lue, opération en cours.
String _resume(NotificationsState etat) => switch (etat) {
      NotificationsInitial() => 'initial',
      NotificationsChargement() => 'chargement',
      NotificationsEchec(:final cause) => 'échec ${cause.name}',
      NotificationsChargees(:final notifications, :final operation) => [
          'chargées',
          for (final notification in notifications) '${notification.id}${notification.lue ? '' : '*'}',
          if (operation != OperationNotifications.aucune) '[${operation.name}]',
        ].join(' '),
    };

const _boite = 'chargées n-1* n-2 n-3* n-4 n-5 n-6 n-7';
const _boiteLue = 'chargées n-1 n-2 n-3 n-4 n-5 n-6 n-7';

class _ObservateurErreurs extends BlocObserver {
  final List<Object> erreurs = [];

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    erreurs.add(error);
    super.onError(bloc, error, stackTrace);
  }
}

void main() {
  late FakeNotificationRepository depot;
  late NotificationsCubit cubit;

  setUp(() {
    depot = FakeNotificationRepository();
    cubit = NotificationsCubit(depot);
  });

  tearDown(() => cubit.close());

  Future<List<String>> resumesPendant(Future<void> Function() action, {NotificationsCubit? de}) async =>
      (await etatsEmisPendant(de ?? cubit, action)).map(_resume).toList();

  /// Cubit observé : l'observateur des blocs est capturé à la construction du cubit.
  NotificationsCubit cubitObserve(_ObservateurErreurs observateur) {
    final precedent = Bloc.observer;
    Bloc.observer = observateur;
    addTearDown(() => Bloc.observer = precedent);
    final observe = NotificationsCubit(depot);
    addTearDown(observe.close);
    return observe;
  }

  test('état initial', () {
    expect(_resume(cubit.state), 'initial');
  });

  group('charger (ouverture de la page)', () {
    test('succès : chargement, puis la boîte du serveur, dans son ordre', () async {
      expect(await resumesPendant(cubit.charger), ['chargement', _boite]);
      expect(depot.nbLectures, 1);
    });

    test('compteur : nombre de non lues de la liste affichée', () async {
      await cubit.charger();

      expect((cubit.state as NotificationsChargees).nonLues, 2);
    });

    test('boîte vide : chargée, sans notification', () async {
      depot.notifications = [];

      expect(await resumesPendant(cubit.charger), ['chargement', 'chargées']);
      expect((cubit.state as NotificationsChargees).nonLues, 0);
    });

    final echecs = <Object, String>{
      const NetworkFailure(): 'échec horsLigne',
      const ServerFailure('Réponse HTTP 500'): 'échec inconnue',
      const UnauthorizedFailure(): 'échec inconnue',
      const NotFoundFailure('absent'): 'échec introuvable',
    };
    for (final MapEntry(key: erreur, value: attendu) in echecs.entries) {
      test('échec ${erreur.runtimeType} : « $attendu »', () async {
        depot.erreurLecture = erreur;

        expect(await resumesPendant(cubit.charger), ['chargement', attendu]);
      });
    }

    test('« Réessayer » après un échec : nouvelle lecture, puis la boîte', () async {
      depot.erreurLecture = const NetworkFailure();
      await cubit.charger();
      depot.erreurLecture = null;

      expect(await resumesPendant(cubit.charger), ['chargement', _boite]);
      expect(depot.nbLectures, 2);
    });

    test('ignoré pendant un chargement : une seule lecture', () async {
      depot.lectureRetenue = Completer<void>();
      final premier = cubit.charger();
      await cubit.charger();
      depot.lectureRetenue!.complete();
      await premier;

      expect(depot.nbLectures, 1);
      expect(_resume(cubit.state), _boite);
    });

    test('ignoré une fois la boîte chargée (c’est « actualiser » qui relit)', () async {
      await cubit.charger();

      expect(await resumesPendant(cubit.charger), isEmpty);
      expect(depot.nbLectures, 1);
    });

    test('erreur inattendue : signalée à l’observateur, la page sort quand même du chargement', () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);
      depot.erreurLecture = StateError('corps inattendu');

      expect(await resumesPendant(observe.charger, de: observe), ['chargement', 'échec inconnue']);
      expect(observateur.erreurs, [isA<StateError>()]);
    });

    test('échec attendu (Failure) : rien n’est signalé à l’observateur', () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);
      depot.erreurLecture = const NetworkFailure();

      await observe.charger();

      expect(observateur.erreurs, isEmpty);
    });

    for (final (nom, erreur) in [('réussie', null), ('en échec', const NetworkFailure())]) {
      test('page fermée pendant une lecture $nom : ni émission ni erreur', () async {
        final observateur = _ObservateurErreurs();
        final observe = cubitObserve(observateur);
        depot
          ..lectureRetenue = Completer<void>()
          ..erreurLecture = erreur;
        final chargement = observe.charger();
        await observe.close();

        depot.lectureRetenue!.complete();
        await chargement;

        expect(_resume(observe.state), 'chargement');
        expect(observateur.erreurs, isEmpty);
      });
    }
  });

  group('actualiser (tirer pour actualiser)', () {
    setUp(() => cubit.charger());

    test('relit la boîte sans la masquer : liste conservée pendant la lecture, puis remplacée', () async {
      depot.notifications = [
        notificationDeTest(id: 'n-0', recueA: DateTime(2026, 12, 26, 9, 55)),
        ...depot.notifications,
      ];

      late ResultatAction resultat;
      expect(await resumesPendant(() async => resultat = await cubit.actualiser()), [
        '$_boite [actualisation]',
        'chargées n-0* n-1* n-2 n-3* n-4 n-5 n-6 n-7',
      ]);
      expect(resultat, const ActionReussie());
      expect(depot.nbLectures, 2);
    });

    test('échec : la liste affichée reste, l’échec est rendu avec sa cause', () async {
      depot.erreurLecture = const NetworkFailure();

      late ResultatAction resultat;
      expect(await resumesPendant(() async => resultat = await cubit.actualiser()), [
        '$_boite [actualisation]',
        _boite,
      ]);
      expect(resultat, const ActionEchouee(CauseEchecChargement.horsLigne));
    });

    test('erreur inattendue : signalée à l’observateur, rendue comme échec inconnu', () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);
      await observe.charger();
      depot.erreurLecture = StateError('corps inattendu');

      expect(await observe.actualiser(), const ActionEchouee(CauseEchecChargement.inconnue));
      expect(observateur.erreurs, [isA<StateError>()]);
      expect(_resume(observe.state), _boite);
    });

    test('ignorée avant que la boîte soit chargée', () async {
      final neuf = NotificationsCubit(depot);
      addTearDown(neuf.close);

      expect(await neuf.actualiser(), const ActionIgnoree());
      expect(_resume(neuf.state), 'initial');
      expect(depot.nbLectures, 1);
    });

    test('ignorée après un échec du chargement (c’est « Réessayer » qui relit)', () async {
      final neuf = NotificationsCubit(depot);
      addTearDown(neuf.close);
      depot.erreurLecture = const NetworkFailure();
      await neuf.charger();

      expect(await neuf.actualiser(), const ActionIgnoree());
      expect(_resume(neuf.state), 'échec horsLigne');
    });

    test('ignorée pendant une autre actualisation', () async {
      depot.lectureRetenue = Completer<void>();
      final premiere = cubit.actualiser();

      expect(await cubit.actualiser(), const ActionIgnoree());
      depot.lectureRetenue!.complete();
      expect(await premiere, const ActionReussie());
      expect(depot.nbLectures, 2);
    });

    test('ignorée pendant le marquage (sa réponse écraserait le marquage)', () async {
      depot.marquageRetenu = Completer<void>();
      final marquage = cubit.toutMarquerLu();

      expect(await cubit.actualiser(), const ActionIgnoree());
      depot.marquageRetenu!.complete();
      await marquage;
      expect(depot.nbLectures, 1);
      expect(_resume(cubit.state), _boiteLue);
    });

    test('page fermée pendant l’actualisation : ni émission ni erreur', () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);
      await observe.charger();
      depot
        ..lectureRetenue = Completer<void>()
        ..erreurLecture = StateError('corps inattendu');
      final actualisation = observe.actualiser();
      await observe.close();

      depot.lectureRetenue!.complete();
      await actualisation;

      expect(_resume(observe.state), '$_boite [actualisation]');
      expect(observateur.erreurs, isEmpty);
    });
  });

  group('toutMarquerLu', () {
    setUp(() => cubit.charger());

    test('succès : une requête, toutes lues, compteur à zéro', () async {
      late ResultatAction resultat;
      expect(await resumesPendant(() async => resultat = await cubit.toutMarquerLu()), [
        '$_boite [marquage]',
        _boiteLue,
      ]);
      expect(resultat, const ActionReussie());
      expect(depot.nbMarquages, 1);
      expect((cubit.state as NotificationsChargees).nonLues, 0);
    });

    test('le marquage ne relit pas la boîte et ne touche qu’à l’état « lue »', () async {
      final avant = (cubit.state as NotificationsChargees).notifications;

      await cubit.toutMarquerLu();

      final apres = (cubit.state as NotificationsChargees).notifications;
      expect(depot.nbLectures, 1);
      expect(apres.map((n) => (n.id, n.titre, n.message, n.recueLe)),
          avant.map((n) => (n.id, n.titre, n.message, n.recueLe)));
    });

    test('échec hors ligne : rien n’est marqué, la cause est rendue', () async {
      depot.erreurMarquage = const NetworkFailure();

      late ResultatAction resultat;
      expect(await resumesPendant(() async => resultat = await cubit.toutMarquerLu()), [
        '$_boite [marquage]',
        _boite,
      ]);
      expect(resultat, const ActionEchouee(CauseEchecChargement.horsLigne));
      expect((cubit.state as NotificationsChargees).nonLues, 2);
    });

    test('échec serveur : cause inconnue', () async {
      depot.erreurMarquage = const ServerFailure('Réponse HTTP 500');

      expect(await cubit.toutMarquerLu(), const ActionEchouee(CauseEchecChargement.inconnue));
    });

    test('erreur inattendue : signalée à l’observateur', () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);
      await observe.charger();
      depot.erreurMarquage = StateError('inattendu');

      expect(await observe.toutMarquerLu(), const ActionEchouee(CauseEchecChargement.inconnue));
      expect(observateur.erreurs, [isA<StateError>()]);
    });

    test('rien à marquer : ni requête ni état', () async {
      depot.notifications = [for (final n in depot.notifications) n.marqueeLue()];
      await cubit.actualiser();

      late ResultatAction resultat;
      expect(await resumesPendant(() async => resultat = await cubit.toutMarquerLu()), isEmpty);
      expect(resultat, const ActionIgnoree());
      expect(depot.nbMarquages, 0);
    });

    test('double appui : une seule requête', () async {
      depot.marquageRetenu = Completer<void>();
      final premier = cubit.toutMarquerLu();

      expect(await cubit.toutMarquerLu(), const ActionIgnoree());
      depot.marquageRetenu!.complete();
      expect(await premier, const ActionReussie());
      expect(depot.nbMarquages, 1);
    });

    test('ignoré pendant une actualisation', () async {
      depot.lectureRetenue = Completer<void>();
      final actualisation = cubit.actualiser();

      expect(await cubit.toutMarquerLu(), const ActionIgnoree());
      depot.lectureRetenue!.complete();
      await actualisation;
      expect(depot.nbMarquages, 0);
    });

    test('ignoré avant que la boîte soit chargée', () async {
      final neuf = NotificationsCubit(depot);
      addTearDown(neuf.close);

      expect(await neuf.toutMarquerLu(), const ActionIgnoree());
      expect(depot.nbMarquages, 0);
    });

    for (final (nom, erreur) in [('réussi', null), ('en échec', StateError('inattendu'))]) {
      test('page fermée pendant un marquage $nom : ni émission ni erreur', () async {
        final observateur = _ObservateurErreurs();
        final observe = cubitObserve(observateur);
        await observe.charger();
        depot
          ..marquageRetenu = Completer<void>()
          ..erreurMarquage = erreur;
        final marquage = observe.toutMarquerLu();
        await observe.close();

        depot.marquageRetenu!.complete();
        await marquage;

        expect(_resume(observe.state), '$_boite [marquage]');
        expect(observateur.erreurs, isEmpty);
      });
    }
  });
}
