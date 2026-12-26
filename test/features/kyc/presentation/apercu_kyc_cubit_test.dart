import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/statut_kyc.dart';
import 'package:kartier_mobile/features/kyc/presentation/viewmodels/apercu_kyc_cubit.dart';

import '../../../helpers/etats_emis.dart';
import '../fakes/dossiers_kyc_exemples.dart';
import '../fakes/fakes_kyc.dart';

class _Observateur extends BlocObserver {
  final List<Object> erreurs = [];

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    erreurs.add(error);
    super.onError(bloc, error, stackTrace);
  }
}

void main() {
  late FakeKycRepository depot;
  late _Observateur observateur;
  late BlocObserver observateurDOrigine;

  setUp(() {
    observateurDOrigine = Bloc.observer;
    observateur = _Observateur();
    Bloc.observer = observateur;
    depot = FakeKycRepository();
  });

  tearDown(() => Bloc.observer = observateurDOrigine);

  ApercuKycCubit cubit() {
    final c = ApercuKycCubit(depot);
    addTearDown(c.close);
    return c;
  }

  test('en chargement d’emblée, puis le statut du dossier', () async {
    depot.dossier = dossierRefuse();
    final c = cubit();
    expect(c.state, const ApercuKycChargement());

    final etats = await etatsEmisPendant(c, c.charger);

    expect(etats, [const ApercuKycCharge(StatutKyc.refusee)]);
  });

  test('échec attendu (hors ligne, 403…) : indisponible, sans anomalie', () async {
    depot.erreurConsultation = const ForbiddenFailure();
    final c = cubit();

    await c.charger();

    expect(c.state, const ApercuKycIndisponible());
    expect(observateur.erreurs, isEmpty);
  });

  test('erreur imprévue : indisponible, anomalie signalée', () async {
    depot.erreurConsultation = StateError('bogue');
    final c = cubit();

    await c.charger();

    expect(c.state, const ApercuKycIndisponible());
    expect(observateur.erreurs.single, isA<StateError>());
  });

  test('relecture (retour de la page de vérification) : l’ancien statut reste affiché jusqu’au nouveau', () async {
    final c = cubit();
    await c.charger();
    depot.dossier = dossierEnAttente();

    final etats = await etatsEmisPendant(c, c.charger);

    expect(etats, [const ApercuKycCharge(StatutKyc.enAttente)]);
  });

  test('nouvelle tentative après un échec : repasse par le chargement', () async {
    depot.erreurConsultation = const NetworkFailure();
    final c = cubit();
    await c.charger();
    depot.erreurConsultation = null;

    final etats = await etatsEmisPendant(c, c.charger);

    expect(etats, [const ApercuKycChargement(), const ApercuKycCharge(StatutKyc.nonSoumis)]);
  });

  test('relecture qui échoue : indisponible plutôt qu’un statut périmé', () async {
    final c = cubit();
    await c.charger();
    depot.erreurConsultation = const NetworkFailure();

    await c.charger();

    expect(c.state, const ApercuKycIndisponible());
  });

  test('un seul appel à la fois', () async {
    depot.consultationRetenue = Completer<void>();
    final c = cubit();
    final premiere = c.charger();

    await c.charger();
    depot.consultationRetenue!.complete();
    await premiere;

    expect(depot.consultations, 1);
  });

  test('après la fin d’une lecture, une autre est possible', () async {
    final c = cubit();
    await c.charger();
    await c.charger();

    expect(depot.consultations, 2);
  });

  test('fermé pendant la lecture : rien n’est émis', () async {
    depot.consultationRetenue = Completer<void>();
    final c = cubit();
    final lecture = c.charger();
    await c.close();
    depot.consultationRetenue!.complete();

    await lecture;

    expect(observateur.erreurs, isEmpty);
  });

  test('fermé pendant une lecture qui échoue : rien n’est émis', () async {
    depot.consultationRetenue = Completer<void>();
    depot.erreurConsultation = StateError('bogue');
    final c = cubit();
    final lecture = c.charger();
    await c.close();
    depot.consultationRetenue!.complete();

    await lecture;

    expect(observateur.erreurs, isEmpty);
  });
}
