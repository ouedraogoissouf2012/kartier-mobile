import 'package:flutter/widgets.dart';

import 'configuration_serveur.dart';
import 'configuration_serveur_invalide.dart';
import 'ecran_configuration_invalide.dart';

/// Lit la configuration du serveur au démarrage (#22).
///
/// Invalide : l'erreur est signalée (journal de l'appareil, y compris en production), [afficher] reçoit l'écran qui
/// l'explique, et le démarrage s'arrête là (`null`) : aucune requête ne part, aucune adresse de repli. Toute autre
/// erreur de [lire] est un défaut du code : elle remonte telle quelle.
ConfigurationServeur? configurationAuDemarrage({
  required ConfigurationServeur Function() lire,
  required void Function(Widget ecran) afficher,
}) {
  try {
    return lire();
  } on ConfigurationServeurInvalide catch (erreur, pile) {
    FlutterError.reportError(FlutterErrorDetails(
      exception: erreur,
      stack: pile,
      library: 'configuration du serveur',
      context: ErrorDescription('au démarrage de Kartier'),
    ));
    afficher(EcranConfigurationInvalide(erreur: erreur));
    return null;
  }
}
