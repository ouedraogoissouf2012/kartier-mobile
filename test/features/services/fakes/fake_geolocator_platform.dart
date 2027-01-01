import 'package:geolocator/geolocator.dart';

/// Substitut du greffon `geolocator` au niveau de son interface de plateforme : la vraie classe
/// `Geolocator` (et donc le vrai adaptateur `LocalisationGeolocator`) tourne, seul l'appareil est
/// simulé. `extends` (et non `implements`) : c'est ce qu'exige `GeolocatorPlatform.instance`.
class FakeGeolocatorPlatform extends GeolocatorPlatform {
  bool serviceActive = true;
  LocationPermission permission = LocationPermission.whileInUse;

  /// Réponse de l'utilisateur à la demande d'autorisation.
  LocationPermission reponseALaDemande = LocationPermission.whileInUse;

  /// Erreur levée par `getCurrentPosition` à la place d'une position.
  Object? erreurPosition;

  double latitude = 5.3484;
  double longitude = -4.0305;

  final List<String> appels = [];

  /// Réglages reçus par le dernier `getCurrentPosition`.
  LocationSettings? reglagesRecus;

  @override
  Future<bool> isLocationServiceEnabled() async {
    appels.add('isLocationServiceEnabled');
    return serviceActive;
  }

  @override
  Future<LocationPermission> checkPermission() async {
    appels.add('checkPermission');
    return permission;
  }

  @override
  Future<LocationPermission> requestPermission() async {
    appels.add('requestPermission');
    return reponseALaDemande;
  }

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) async {
    appels.add('getCurrentPosition');
    reglagesRecus = locationSettings;
    final erreur = erreurPosition;
    if (erreur != null) throw erreur;
    return Position(
      latitude: latitude,
      longitude: longitude,
      timestamp: DateTime.utc(2026, 12, 26, 10),
      accuracy: 8,
      altitude: 12,
      altitudeAccuracy: 3,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }
}
