import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:kartier_mobile/features/services/data/services/localisation_geolocator.dart';
import 'package:kartier_mobile/features/services/domain/entities/position_appareil.dart';
import 'package:kartier_mobile/features/services/domain/services/localisation_appareil.dart';

import '../fakes/fake_geolocator_platform.dart';

void main() {
  late GeolocatorPlatform plateformeDOrigine;
  late FakeGeolocatorPlatform appareil;
  const localisation = LocalisationGeolocator();

  setUp(() {
    plateformeDOrigine = GeolocatorPlatform.instance;
    appareil = FakeGeolocatorPlatform();
    GeolocatorPlatform.instance = appareil;
  });

  tearDown(() => GeolocatorPlatform.instance = plateformeDOrigine);

  Matcher echec(MotifEchecLocalisation motif) =>
      throwsA(isA<EchecLocalisation>().having((e) => e.motif, 'motif', motif));

  group('position obtenue', () {
    test('autorisation déjà donnée : la position, sans redemander', () async {
      final position = await localisation.positionActuelle();

      expect(position, const PositionAppareil(latitude: 5.3484, longitude: -4.0305));
      expect(appareil.appels, ['isLocationServiceEnabled', 'checkPermission', 'getCurrentPosition']);
    });

    test('précision élevée, 10 secondes au plus (comme avant le port)', () async {
      await localisation.positionActuelle();

      expect(appareil.reglagesRecus?.accuracy, LocationAccuracy.high);
      expect(appareil.reglagesRecus?.timeLimit, const Duration(seconds: 10));
    });

    test('autorisation refusée jusqu’ici : demandée une fois, puis la position si l’utilisateur accepte', () async {
      appareil.permission = LocationPermission.denied;
      appareil.reponseALaDemande = LocationPermission.whileInUse;

      await localisation.positionActuelle();

      expect(appareil.appels, ['isLocationServiceEnabled', 'checkPermission', 'requestPermission', 'getCurrentPosition']);
    });

    test('autorisation indéterminable (navigateur) : la position est demandée', () async {
      appareil.permission = LocationPermission.unableToDetermine;

      await localisation.positionActuelle();

      expect(appareil.appels, isNot(contains('requestPermission')));
      expect(appareil.appels.last, 'getCurrentPosition');
    });
  });

  group('position impossible : échec typé, jamais une position inventée', () {
    test('localisation coupée sur l’appareil : rien d’autre n’est tenté', () async {
      appareil.serviceActive = false;

      await expectLater(localisation.positionActuelle(), echec(MotifEchecLocalisation.serviceDesactive));
      expect(appareil.appels, ['isLocationServiceEnabled']);
    });

    test('refus durable déjà connu : aucune demande (le système ne l’afficherait pas)', () async {
      appareil.permission = LocationPermission.deniedForever;

      await expectLater(
        localisation.positionActuelle(),
        echec(MotifEchecLocalisation.permissionRefuseeDefinitivement),
      );
      expect(appareil.appels, ['isLocationServiceEnabled', 'checkPermission']);
    });

    test('l’utilisateur refuse à la demande', () async {
      appareil.permission = LocationPermission.denied;
      appareil.reponseALaDemande = LocationPermission.denied;

      await expectLater(localisation.positionActuelle(), echec(MotifEchecLocalisation.permissionRefusee));
      expect(appareil.appels, isNot(contains('getCurrentPosition')));
    });

    test('l’utilisateur refuse durablement à la demande', () async {
      appareil.permission = LocationPermission.denied;
      appareil.reponseALaDemande = LocationPermission.deniedForever;

      await expectLater(
        localisation.positionActuelle(),
        echec(MotifEchecLocalisation.permissionRefuseeDefinitivement),
      );
      expect(appareil.appels, isNot(contains('getCurrentPosition')));
    });

    test('aucune position dans le délai : indisponible', () async {
      appareil.erreurPosition = TimeoutException('pas de fix', const Duration(seconds: 10));

      await expectLater(localisation.positionActuelle(), echec(MotifEchecLocalisation.indisponible));
    });

    test('localisation coupée pendant la mesure', () async {
      appareil.erreurPosition = const LocationServiceDisabledException();

      await expectLater(localisation.positionActuelle(), echec(MotifEchecLocalisation.serviceDesactive));
    });

    test('autorisation retirée pendant la mesure', () async {
      appareil.erreurPosition = const PermissionDeniedException('retirée');

      await expectLater(localisation.positionActuelle(), echec(MotifEchecLocalisation.permissionRefusee));
    });

    test('erreur imprévue du greffon : propagée telle quelle (anomalie, pas un refus)', () async {
      appareil.erreurPosition = StateError('greffon');

      await expectLater(localisation.positionActuelle(), throwsStateError);
    });
  });
}
