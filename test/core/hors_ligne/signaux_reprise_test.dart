import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/hors_ligne/signaux_reprise.dart';

void main() {
  late StreamController<List<ConnectivityResult>> connectivite;
  late StreamController<void> premierPlan;
  late SignauxRepriseSysteme signaux;
  late List<void> reprises;
  late StreamSubscription<void> abonnement;

  setUp(() {
    connectivite = StreamController<List<ConnectivityResult>>();
    premierPlan = StreamController<void>();
    signaux = SignauxRepriseSysteme(
      connectivite: () => connectivite.stream,
      retoursAuPremierPlan: () => premierPlan.stream,
    );
    reprises = [];
    abonnement = signaux.reprises.listen(reprises.add);
  });

  tearDown(() => abonnement.cancel());

  Future<int> apres(List<List<ConnectivityResult>> etats) async {
    for (final etat in etats) {
      connectivite.add(etat);
    }
    await Future<void>.delayed(Duration.zero);
    return reprises.length;
  }

  const aucun = [ConnectivityResult.none];
  const wifi = [ConnectivityResult.wifi];
  const mobile = [ConnectivityResult.mobile];

  test('premier état connu, même connecté : pas une reprise (la file s’est lancée au démarrage)', () async {
    expect(await apres([wifi]), 0);
  });

  test('retour du réseau (aucun → Wi-Fi) : une reprise', () async {
    expect(await apres([aucun, wifi]), 1);
  });

  test('passage d’un réseau à l’autre (Wi-Fi → données mobiles) : une reprise', () async {
    expect(await apres([wifi, mobile]), 1);
  });

  test('perte du réseau : aucune reprise', () async {
    expect(await apres([wifi, aucun]), 0);
  });

  test('même état répété : une seule reprise', () async {
    expect(await apres([aucun, wifi, wifi, wifi]), 1);
  });

  test('ordre des résultats indifférent (Wi-Fi + VPN)', () async {
    expect(
      await apres([
        aucun,
        [ConnectivityResult.wifi, ConnectivityResult.vpn],
        [ConnectivityResult.vpn, ConnectivityResult.wifi],
      ]),
      1,
    );
  });

  test('retour au premier plan : une reprise', () async {
    premierPlan.add(null);
    await Future<void>.delayed(Duration.zero);

    expect(reprises, hasLength(1));
  });

  test('erreur du greffon de connectivité : ignorée, les signaux suivants passent', () async {
    connectivite.addError(StateError('greffon'));
    expect(await apres([aucun, wifi]), 1);
  });

  test('désabonnement : les sources sont libérées', () async {
    await abonnement.cancel();

    expect(connectivite.hasListener, isFalse);
    expect(premierPlan.hasListener, isFalse);
  });
}
