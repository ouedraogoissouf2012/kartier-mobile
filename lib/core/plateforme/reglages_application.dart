import 'package:geolocator/geolocator.dart';

/// Ouvre la page de Kartier dans les réglages du système, là où l'utilisateur rend une autorisation
/// qu'il a refusée (appareil photo, position…).
abstract class ReglagesApplication {
  /// Vrai si la page a pu être ouverte.
  Future<bool> ouvrir();
}

/// Par le greffon geolocator, déjà embarqué pour la recherche autour de soi : son `openAppSettings`
/// ouvre `ACTION_APPLICATION_DETAILS_SETTINGS` pour l'application, quelle que soit l'autorisation en
/// cause. Aucun greffon natif de plus à compiler.
class ReglagesApplicationSysteme implements ReglagesApplication {
  const ReglagesApplicationSysteme();

  @override
  Future<bool> ouvrir() => Geolocator.openAppSettings();
}
