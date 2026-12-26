import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/regles_piece_identite.dart';

void main() {
  const regles = ReglesPieceIdentite.standard;

  group('valeurs standard', () {
    test('5 Mio au plus, comme DocumentKyc.TAILLE_MAX_OCTETS du backend (5L * 1024 * 1024)', () {
      expect(regles.tailleMaxOctets, 5242880);
    });

    test('côté le plus long ramené à 2000 pixels ; au plus 52 mégapixels décodés', () {
      expect(regles.coteMaxPixels, 2000);
      expect(regles.pixelsSourceMax, 52000000);
    });

    test('qualités JPEG essayées dans l’ordre, de la meilleure à la plus compacte', () {
      expect(regles.qualitesJpeg, [85, 75, 65]);
    });
  });

  group('dimensionsReduites', () {
    test('photo déjà assez petite : dimensions inchangées, jamais agrandie', () {
      expect(regles.dimensionsReduites(1600, 1200), (1600, 1200));
      expect(regles.dimensionsReduites(1, 1), (1, 1));
    });

    test('côté le plus long exactement à la limite : inchangée', () {
      expect(regles.dimensionsReduites(2000, 1500), (2000, 1500));
      expect(regles.dimensionsReduites(1500, 2000), (1500, 2000));
    });

    test('un pixel au-delà : réduite, côté long à la limite', () {
      expect(regles.dimensionsReduites(2001, 1000), (2000, 1000));
    });

    test('paysage 4000 × 3000 (12 Mpx) : 2000 × 1500', () {
      expect(regles.dimensionsReduites(4000, 3000), (2000, 1500));
    });

    test('portrait 3000 × 4000 : 1500 × 2000', () {
      expect(regles.dimensionsReduites(3000, 4000), (1500, 2000));
    });

    test('proportions gardées à l’arrondi près : 4080 × 3060 → 2000 × 1500', () {
      expect(regles.dimensionsReduites(4080, 3060), (2000, 1500));
    });

    test('arrondi au plus proche : 8160 × 6123 → 2000 × 1501 (6123 × 2000 / 8160 = 1500,7)', () {
      expect(regles.dimensionsReduites(8160, 6123), (2000, 1501));
    });

    test('bande très étroite : jamais moins d’un pixel', () {
      expect(regles.dimensionsReduites(10000, 1), (2000, 1));
    });

    test('limite configurée : appliquée à la place de la valeur standard', () {
      expect(const ReglesPieceIdentite(coteMaxPixels: 100).dimensionsReduites(400, 300), (100, 75));
    });

    for (final (largeur, hauteur) in [(0, 10), (10, 0), (-1, 10)]) {
      test('dimensions $largeur × $hauteur : refusées', () {
        expect(() => regles.dimensionsReduites(largeur, hauteur), throwsArgumentError);
      });
    }
  });
}
