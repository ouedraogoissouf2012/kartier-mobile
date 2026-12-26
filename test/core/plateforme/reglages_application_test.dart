import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:kartier_mobile/core/plateforme/reglages_application.dart';

class _FakeGeolocatorPlatform extends GeolocatorPlatform {
  int ouvertures = 0;
  bool resultat = true;

  @override
  Future<bool> openAppSettings() async {
    ouvertures++;
    return resultat;
  }
}

void main() {
  late GeolocatorPlatform plateformeDOrigine;
  late _FakeGeolocatorPlatform plateforme;

  setUp(() {
    plateformeDOrigine = GeolocatorPlatform.instance;
    plateforme = _FakeGeolocatorPlatform();
    GeolocatorPlatform.instance = plateforme;
  });

  tearDown(() => GeolocatorPlatform.instance = plateformeDOrigine);

  test('ouvre la page de l’application dans les réglages du système, une fois', () async {
    expect(await const ReglagesApplicationSysteme().ouvrir(), isTrue);
    expect(plateforme.ouvertures, 1);
  });

  test('page impossible à ouvrir : faux, sans exception', () async {
    plateforme.resultat = false;

    expect(await const ReglagesApplicationSysteme().ouvrir(), isFalse);
  });
}
