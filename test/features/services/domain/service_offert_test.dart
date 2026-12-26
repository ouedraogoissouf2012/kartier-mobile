import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/services/domain/entities/service_offert.dart';

import '../fakes/pertinences_exemples.dart';

void main() {
  group('distance lisible (carte du résultat et explication de sa pertinence)', () {
    String libelle(double? km) => serviceTrouve('s', distanceKm: km).distanceLabel;

    test('au dixième de kilomètre, avec la virgule décimale', () {
      expect(libelle(1.25), '1,3 km');
      expect(libelle(12), '12,0 km');
      expect(libelle(1), '1,0 km');
    });

    test('en mètres sous 1 km', () {
      expect(libelle(0.5), '500 m');
      expect(libelle(0.042), '42 m');
    });

    test('distance inconnue : rien', () {
      expect(libelle(null), '');
    });
  });

  test('la pertinence est facultative : un service publié n’en a pas', () {
    const service = ServiceOffert(
      id: 's',
      prestataireId: 'p',
      prestataireNom: 'Yao',
      categorie: CategorieService.plomberie,
      titre: 'Fuite',
      disponible: true,
    );

    expect(service.pertinence, isNull);
    expect(serviceTrouve('s', pertinence: pertinenceNote).pertinence, pertinenceNote);
  });
}
