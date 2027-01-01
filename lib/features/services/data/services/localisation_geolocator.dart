import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../../domain/entities/position_appareil.dart';
import '../../domain/services/localisation_appareil.dart';

/// [LocalisationAppareil] par le greffon `geolocator`. Le parcours est celui que `SearchCubit`
/// suivait lui-même avant #17 : service de localisation actif, autorisation (demandée une fois si
/// elle ne l'a pas été), puis une position de précision élevée en 10 secondes au plus.
///
/// Les refus et délais du greffon deviennent des [EchecLocalisation] typés ; toute autre erreur
/// (greffon absent, panne imprévue) est propagée telle quelle : c'est une anomalie, pas un refus.
class LocalisationGeolocator implements LocalisationAppareil {
  const LocalisationGeolocator();

  /// Délai au-delà duquel la position est déclarée indisponible.
  static const delaiMax = Duration(seconds: 10);

  @override
  Future<PositionAppareil> positionActuelle() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const EchecLocalisation(MotifEchecLocalisation.serviceDesactive);
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    switch (permission) {
      case LocationPermission.deniedForever:
        throw const EchecLocalisation(MotifEchecLocalisation.permissionRefuseeDefinitivement);
      case LocationPermission.denied:
        throw const EchecLocalisation(MotifEchecLocalisation.permissionRefusee);
      case LocationPermission.whileInUse || LocationPermission.always || LocationPermission.unableToDetermine:
        break;
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: delaiMax,
      );
      return PositionAppareil(latitude: position.latitude, longitude: position.longitude);
    } on TimeoutException {
      throw const EchecLocalisation(MotifEchecLocalisation.indisponible);
    } on LocationServiceDisabledException {
      throw const EchecLocalisation(MotifEchecLocalisation.serviceDesactive);
    } on PermissionDeniedException {
      throw const EchecLocalisation(MotifEchecLocalisation.permissionRefusee);
    }
  }
}
