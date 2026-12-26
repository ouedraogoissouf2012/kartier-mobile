import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/notifications/presentation/viewmodels/compteur_notifications_cubit.dart';

import '../../../helpers/etats_emis.dart';
import '../fakes/fake_notification_repository.dart';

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
  late CompteurNotificationsCubit compteur;

  setUp(() {
    depot = FakeNotificationRepository();
    compteur = CompteurNotificationsCubit(depot);
  });

  tearDown(() => compteur.close());

  /// Compteur observé : l'observateur des blocs est capturé à la construction du cubit.
  CompteurNotificationsCubit compteurObserve(_ObservateurErreurs observateur) {
    final precedent = Bloc.observer;
    Bloc.observer = observateur;
    addTearDown(() => Bloc.observer = precedent);
    final observe = CompteurNotificationsCubit(depot);
    addTearDown(observe.close);
    return observe;
  }

  void toutLireSurLeServeur() =>
      depot.notifications = [for (final notification in depot.notifications) notification.marqueeLue()];

  test('état initial : aucune non lue connue', () {
    expect(compteur.state, 0);
  });

  test('actualiser : nombre de non lues du serveur (GET /notifications/count, pas la liste)', () async {
    expect(await etatsEmisPendant(compteur, compteur.actualiser), [2]);
    expect(depot.nbComptages, 1);
    expect(depot.nbLectures, 0);
  });

  test('relu après un « tout lire » : retombe à zéro', () async {
    await compteur.actualiser();
    toutLireSurLeServeur();

    expect(await etatsEmisPendant(compteur, compteur.actualiser), [0]);
  });

  test('échec attendu (hors ligne) : la dernière valeur connue reste, rien n’est signalé', () async {
    final observateur = _ObservateurErreurs();
    final observe = compteurObserve(observateur);
    await observe.actualiser();
    depot.erreurCompteur = const NetworkFailure();

    expect(await etatsEmisPendant(observe, observe.actualiser), isEmpty);
    expect(observe.state, 2);
    expect(observateur.erreurs, isEmpty);
  });

  test('erreur inattendue : signalée à l’observateur, la dernière valeur connue reste', () async {
    final observateur = _ObservateurErreurs();
    final observe = compteurObserve(observateur);
    await observe.actualiser();
    depot.erreurCompteur = StateError('corps inattendu');

    await observe.actualiser();

    expect(observe.state, 2);
    expect(observateur.erreurs, [isA<StateError>()]);
  });

  test('la réponse la plus récente gagne : une relecture lente arrivée en dernier est ignorée', () async {
    final lente = Completer<void>();
    depot.comptagesRetenus.add(lente);
    final premiere = compteur.actualiser(); // instantané du serveur : 2 non lues
    toutLireSurLeServeur();

    await compteur.actualiser(); // instantané : 0
    expect(compteur.state, 0);

    lente.complete();
    await premiere;
    expect(compteur.state, 0, reason: 'la réponse périmée (2) ne doit pas écraser la plus récente');
    expect(depot.nbComptages, 2);
  });

  test('une relecture lente en échec, arrivée en dernier, ne signale rien', () async {
    final observateur = _ObservateurErreurs();
    final observe = compteurObserve(observateur);
    final lente = Completer<void>();
    depot.comptagesRetenus.add(lente);
    final premiere = observe.actualiser();
    await observe.actualiser();

    depot.erreurCompteur = StateError('inattendu');
    lente.complete();
    await premiere;

    expect(observe.state, 2);
    expect(observateur.erreurs, isEmpty);
  });

  for (final (nom, erreur) in [('réussie', null), ('en échec', StateError('inattendu'))]) {
    test('accueil fermé pendant une lecture $nom : ni émission ni erreur', () async {
      final observateur = _ObservateurErreurs();
      final observe = compteurObserve(observateur);
      final retenue = Completer<void>();
      depot
        ..comptagesRetenus.add(retenue)
        ..erreurCompteur = erreur;
      final lecture = observe.actualiser();
      await observe.close();

      retenue.complete();
      await lecture;

      expect(observe.state, 0);
      expect(observateur.erreurs, isEmpty);
    });
  }
}
