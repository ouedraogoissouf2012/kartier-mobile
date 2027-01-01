import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/widgets.dart';

/// Moments où le réseau a pu revenir (#15) : la file d'envoi retente alors sans attendre la fin de
/// son délai. Ce ne sont que des déclencheurs : seule une requête réussie prouve le réseau (un Wi-Fi
/// sans accès à Internet est « connecté »).
abstract interface class SignauxReprise {
  /// Un événement par reprise possible. Flux à abonnement unique : un abonné par appel.
  Stream<void> get reprises;
}

/// [SignauxReprise] du système :
/// - le réseau du téléphone change vers un état connecté (connectivity_plus) : retour du Wi-Fi ou
///   des données mobiles, ou passage de l'un à l'autre (l'ancien réseau était peut-être mort) ;
/// - l'application revient au premier plan (le système a pu couper le réseau en arrière-plan).
///
/// Le premier état connu de la connectivité n'est pas une reprise : la file s'est déjà lancée au
/// démarrage. Une erreur du greffon de connectivité est ignorée : il reste le délai de la file.
class SignauxRepriseSysteme implements SignauxReprise {
  SignauxRepriseSysteme({
    required Stream<List<ConnectivityResult>> Function() connectivite,
    required Stream<void> Function() retoursAuPremierPlan,
  })  : _connectivite = connectivite,
        _retoursAuPremierPlan = retoursAuPremierPlan;

  /// Branché sur le système : `Connectivity().onConnectivityChanged` et un `AppLifecycleListener`
  /// (le binding de Flutter doit être initialisé avant le premier abonnement).
  factory SignauxRepriseSysteme.duSysteme() => SignauxRepriseSysteme(
        connectivite: () => Connectivity().onConnectivityChanged,
        retoursAuPremierPlan: _fluxDesRetoursAuPremierPlan,
      );

  final Stream<List<ConnectivityResult>> Function() _connectivite;
  final Stream<void> Function() _retoursAuPremierPlan;

  @override
  Stream<void> get reprises {
    final abonnements = <StreamSubscription<Object?>>[];
    Set<ConnectivityResult>? precedent;
    late final StreamController<void> sortie;
    sortie = StreamController<void>(
      onListen: () {
        abonnements
          ..add(_connectivite().listen(
            (resultats) {
              final actuel = resultats.toSet();
              final avant = precedent;
              precedent = actuel;
              final connecte = actuel.any((r) => r != ConnectivityResult.none);
              if (avant != null && connecte && !setEquals(avant, actuel)) sortie.add(null);
            },
            onError: (Object _) {},
          ))
          ..add(_retoursAuPremierPlan().listen((_) => sortie.add(null), onError: (Object _) {}));
      },
      onCancel: () => Future.wait(abonnements.map((a) => a.cancel())),
    );
    return sortie.stream;
  }

  static Stream<void> _fluxDesRetoursAuPremierPlan() {
    AppLifecycleListener? ecouteur;
    late final StreamController<void> sortie;
    sortie = StreamController<void>(
      onListen: () => ecouteur = AppLifecycleListener(onResume: () => sortie.add(null)),
      onCancel: () => ecouteur?.dispose(),
    );
    return sortie.stream;
  }
}
