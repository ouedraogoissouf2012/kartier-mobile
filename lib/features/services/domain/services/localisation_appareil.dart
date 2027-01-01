import '../entities/position_appareil.dart';

/// Port de géolocalisation de la recherche « autour de moi » (#17, constat de #29) : le cubit de
/// recherche en dépend au lieu d'appeler le greffon `geolocator`, ce qui le rend testable
/// (position, refus, service coupé) avec un substitut. L'implémentation du greffon est dans
/// `data/services/localisation_geolocator.dart`.
abstract class LocalisationAppareil {
  /// Position actuelle de l'appareil, en demandant l'autorisation si besoin.
  ///
  /// Lève [EchecLocalisation] si elle ne peut pas être obtenue.
  Future<PositionAppareil> positionActuelle();
}

/// Pourquoi la position n'a pas pu être obtenue.
enum MotifEchecLocalisation {
  /// La localisation est coupée sur l'appareil.
  serviceDesactive,

  /// L'utilisateur a refusé l'autorisation ; elle pourra être redemandée.
  permissionRefusee,

  /// L'autorisation est refusée durablement : seuls les réglages du système peuvent la rendre.
  permissionRefuseeDefinitivement,

  /// Aucune position obtenue à temps.
  indisponible,
}

/// La position de l'appareil n'a pas pu être obtenue (échec attendu, pas une anomalie).
class EchecLocalisation implements Exception {
  const EchecLocalisation(this.motif);

  final MotifEchecLocalisation motif;

  @override
  String toString() => 'EchecLocalisation(${motif.name})';
}
