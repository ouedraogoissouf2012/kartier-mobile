import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/theme/couleurs_mise_en_avant.dart';
import 'package:kartier_mobile/main.dart';

import '../../helpers/accessibilite.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('thèmes de l’application', () {
    // testWidgets : buildTheme() charge la police Inter (GoogleFonts), qui exige le binding.
    testWidgets('les jetons clairs dans le thème clair, les sombres dans le thème sombre', (tester) async {
      expect(buildTheme().extension<CouleursMiseEnAvant>(), CouleursMiseEnAvant.clair);
      expect(buildDarkTheme().extension<CouleursMiseEnAvant>(), CouleursMiseEnAvant.sombre);
    });

    testWidgets('le fond est le primaryContainer de chaque thème (même famille que la marque)', (tester) async {
      expect(CouleursMiseEnAvant.clair.fond, buildTheme().colorScheme.primaryContainer);
      expect(CouleursMiseEnAvant.sombre.fond, buildDarkTheme().colorScheme.primaryContainer);
    });
  });

  for (final (nom, jetons, minimum) in [
    ('clairs', CouleursMiseEnAvant.clair, 6.8),
    ('sombres', CouleursMiseEnAvant.sombre, 6.6),
  ]) {
    test('jetons $nom : contenu lisible sur son fond (texte ≥ 4,5:1, WCAG AA ; mesuré $minimum)', () {
      expect(contraste(jetons.contenu, jetons.fond), greaterThanOrEqualTo(4.5));
      expect(contraste(jetons.contenu, jetons.fond), greaterThanOrEqualTo(minimum));
    });
  }

  group('de(theme)', () {
    testWidgets('les jetons portés par le thème', (tester) async {
      final perso = CouleursMiseEnAvant.clair.copyWith(fond: const Color(0xFF000000));

      expect(CouleursMiseEnAvant.de(buildTheme()), same(CouleursMiseEnAvant.clair));
      expect(CouleursMiseEnAvant.de(buildDarkTheme()), same(CouleursMiseEnAvant.sombre));
      expect(CouleursMiseEnAvant.de(ThemeData(extensions: [perso])), same(perso));
    });

    test('thème sans ces jetons : ceux de sa luminosité, jamais une couleur illisible', () {
      expect(CouleursMiseEnAvant.de(ThemeData()), same(CouleursMiseEnAvant.clair));
      expect(CouleursMiseEnAvant.de(ThemeData(brightness: Brightness.dark)), same(CouleursMiseEnAvant.sombre));
    });
  });

  group('extension de thème', () {
    const noir = Color(0xFF000000);

    test('copyWith : ne remplace que la couleur donnée', () {
      expect(CouleursMiseEnAvant.clair.copyWith(), CouleursMiseEnAvant.clair);
      expect(CouleursMiseEnAvant.clair.copyWith(fond: noir), isNot(CouleursMiseEnAvant.clair));
      expect(CouleursMiseEnAvant.clair.copyWith(contenu: noir), isNot(CouleursMiseEnAvant.clair));
      expect(
        CouleursMiseEnAvant.clair.copyWith(fond: noir),
        const CouleursMiseEnAvant(fond: noir, contenu: Color(0xFF7C2D12)),
      );
      expect(
        CouleursMiseEnAvant.clair.copyWith(contenu: noir),
        const CouleursMiseEnAvant(fond: Color(0xFFF9D5BC), contenu: noir),
      );
    });

    test('lerp : du clair au sombre, couleur par couleur ; autre extension : inchangé', () {
      const clair = CouleursMiseEnAvant.clair;
      const sombre = CouleursMiseEnAvant.sombre;

      expect(clair.lerp(sombre, 0), clair);
      expect(clair.lerp(sombre, 1), sombre);
      final milieu = clair.lerp(sombre, 0.5);
      expect(milieu.fond, Color.lerp(clair.fond, sombre.fond, 0.5));
      expect(milieu.contenu, Color.lerp(clair.contenu, sombre.contenu, 0.5));
      expect(clair.lerp(null, 0.5), same(clair));
    });
  });
}
