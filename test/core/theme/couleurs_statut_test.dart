import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/theme/couleurs_statut.dart';
import 'package:kartier_mobile/main.dart';

import '../../helpers/accessibilite.dart';

/// Les six couleurs, dans un ordre fixe, pour comparer deux jeux de jetons.
List<Color> _toutes(CouleursStatut c) => [
      c.fondSucces,
      c.contenuSucces,
      c.fondAttention,
      c.contenuAttention,
      c.fondDanger,
      c.contenuDanger,
    ];

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('thèmes de l’application', () {
    // testWidgets : buildTheme() charge la police Inter (GoogleFonts), qui exige le binding.
    testWidgets('les jetons clairs dans le thème clair, les sombres dans le thème sombre', (tester) async {
      expect(buildTheme().extension<CouleursStatut>(), CouleursStatut.clair);
      expect(buildDarkTheme().extension<CouleursStatut>(), CouleursStatut.sombre);
    });

    test('les deux jeux diffèrent couleur par couleur (chacun adapté à son fond)', () {
      final clair = _toutes(CouleursStatut.clair);
      final sombre = _toutes(CouleursStatut.sombre);
      for (var i = 0; i < clair.length; i++) {
        expect(clair[i], isNot(sombre[i]), reason: 'couleur n° $i');
      }
    });

    test('les trois statuts se distinguent dans chaque jeu', () {
      for (final jetons in [CouleursStatut.clair, CouleursStatut.sombre]) {
        expect({jetons.fondSucces, jetons.fondAttention, jetons.fondDanger}, hasLength(3));
        expect({jetons.contenuSucces, jetons.contenuAttention, jetons.contenuDanger}, hasLength(3));
      }
    });
  });

  for (final (nom, jetons) in [('clairs', CouleursStatut.clair), ('sombres', CouleursStatut.sombre)]) {
    test('jetons $nom : chaque contenu est lisible sur son fond (texte ≥ 4,5:1, WCAG AA)', () {
      expect(contraste(jetons.contenuSucces, jetons.fondSucces), greaterThanOrEqualTo(4.5));
      expect(contraste(jetons.contenuAttention, jetons.fondAttention), greaterThanOrEqualTo(4.5));
      expect(contraste(jetons.contenuDanger, jetons.fondDanger), greaterThanOrEqualTo(4.5));
    });
  }

  group('de(theme)', () {
    testWidgets('les jetons portés par le thème', (tester) async {
      final perso = CouleursStatut.clair.copyWith(fondSucces: const Color(0xFF000000));

      expect(CouleursStatut.de(buildTheme()), same(CouleursStatut.clair));
      expect(CouleursStatut.de(buildDarkTheme()), same(CouleursStatut.sombre));
      expect(CouleursStatut.de(ThemeData(extensions: [perso])), same(perso));
    });

    test('thème sans ces jetons : ceux de sa luminosité, jamais une couleur illisible', () {
      expect(CouleursStatut.de(ThemeData()), same(CouleursStatut.clair));
      expect(CouleursStatut.de(ThemeData(brightness: Brightness.dark)), same(CouleursStatut.sombre));
    });
  });

  group('extension de thème', () {
    const noir = Color(0xFF000000);

    test('copyWith : ne remplace que la couleur donnée', () {
      final base = _toutes(CouleursStatut.clair);
      final copies = [
        CouleursStatut.clair.copyWith(fondSucces: noir),
        CouleursStatut.clair.copyWith(contenuSucces: noir),
        CouleursStatut.clair.copyWith(fondAttention: noir),
        CouleursStatut.clair.copyWith(contenuAttention: noir),
        CouleursStatut.clair.copyWith(fondDanger: noir),
        CouleursStatut.clair.copyWith(contenuDanger: noir),
      ];
      for (var i = 0; i < copies.length; i++) {
        expect(_toutes(copies[i]), [for (var j = 0; j < base.length; j++) j == i ? noir : base[j]],
            reason: 'copyWith de la couleur n° $i');
        expect(copies[i], isNot(CouleursStatut.clair), reason: 'l’égalité compare la couleur n° $i');
      }
      expect(CouleursStatut.clair.copyWith(), CouleursStatut.clair);
    });

    test('lerp : de l’un à l’autre, couleur par couleur', () {
      const clair = CouleursStatut.clair;
      const sombre = CouleursStatut.sombre;

      expect(clair.lerp(sombre, 0), clair);
      expect(clair.lerp(sombre, 1), sombre);
      final milieu = _toutes(clair.lerp(sombre, 0.5));
      final attendu = [
        for (var i = 0; i < milieu.length; i++) Color.lerp(_toutes(clair)[i], _toutes(sombre)[i], 0.5)!,
      ];
      expect(milieu, attendu);
    });

    test('lerp vers rien : inchangé', () {
      expect(CouleursStatut.clair.lerp(null, 0.5), same(CouleursStatut.clair));
      expect(CouleursStatut.sombre.lerp(null, 0.5), same(CouleursStatut.sombre));
    });

    test('égalité par valeur, pour que ThemeData compare ses extensions', () {
      expect(CouleursStatut.clair.copyWith(), CouleursStatut.clair);
      expect(CouleursStatut.clair.copyWith().hashCode, CouleursStatut.clair.hashCode);
      expect(CouleursStatut.clair, isNot(CouleursStatut.sombre));
    });
  });
}
