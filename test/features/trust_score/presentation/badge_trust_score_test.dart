import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/theme/couleurs_statut.dart';
import 'package:kartier_mobile/features/trust_score/domain/entities/apercu_trust_score.dart';
import 'package:kartier_mobile/features/trust_score/presentation/widgets/badge_trust_score.dart';
import 'package:kartier_mobile/main.dart';

import '../../../helpers/accessibilite.dart';

/// Ce que le badge doit montrer pour un score donné, et le statut du thème qui le colore.
typedef _Attendu = ({
  int score,
  String texte,
  String semantique,
  IconData icone,
  (Color, Color) Function(CouleursStatut) couleurs,
});

final _parNiveau = <_Attendu>[
  (
    score: 12,
    texte: 'Confiance faible · 12/100',
    semantique: 'Score de confiance : 12 sur 100, confiance faible',
    icone: Icons.signal_cellular_alt_1_bar_rounded,
    couleurs: (c) => (c.fondDanger, c.contenuDanger),
  ),
  (
    score: 55,
    texte: 'Confiance moyenne · 55/100',
    semantique: 'Score de confiance : 55 sur 100, confiance moyenne',
    icone: Icons.signal_cellular_alt_2_bar_rounded,
    couleurs: (c) => (c.fondAttention, c.contenuAttention),
  ),
  (
    score: 85,
    texte: 'Confiance élevée · 85/100',
    semantique: 'Score de confiance : 85 sur 100, confiance élevée',
    icone: Icons.signal_cellular_alt_rounded,
    couleurs: (c) => (c.fondSucces, c.contenuSucces),
  ),
];

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> monter(
    WidgetTester tester,
    ApercuTrustScore apercu, {
    ThemeData? theme,
    double echelleTexte = 1,
    double largeur = 360,
  }) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = Size(largeur * 3, 400 * 3);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? buildTheme(),
        builder: (context, enfant) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(echelleTexte)),
          child: enfant!,
        ),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Align(alignment: Alignment.topLeft, child: BadgeTrustScore(apercu: apercu)),
          ),
        ),
      ),
    );
  }

  Color fond(WidgetTester tester) => (tester
          .widget<DecoratedBox>(
            find.descendant(of: find.byType(BadgeTrustScore), matching: find.byType(DecoratedBox)),
          )
          .decoration as BoxDecoration)
      .color!;

  Icon icone(WidgetTester tester) => tester.widget<Icon>(
        find.descendant(of: find.byType(BadgeTrustScore), matching: find.byType(Icon)),
      );

  Finder texteDuBadge() =>
      find.descendant(of: find.byType(BadgeTrustScore), matching: find.byType(Text));

  group('score calculé : un niveau, dit par un libellé, une icône et une couleur', () {
    for (final attendu in _parNiveau) {
      testWidgets('score ${attendu.score} : « ${attendu.texte} »', (tester) async {
        await monter(tester, ApercuTrustScore.calcule(attendu.score));

        expect(find.text(attendu.texte), findsOneWidget);
        expect(icone(tester).icon, attendu.icone);
      });
    }

    testWidgets('les trois niveaux se distinguent sans la couleur : libellés et icônes différents',
        (tester) async {
      final textes = <String>{};
      final icones = <IconData?>{};
      for (final attendu in _parNiveau) {
        await monter(tester, ApercuTrustScore.calcule(attendu.score));
        textes.add(tester.widget<Text>(texteDuBadge()).data!);
        icones.add(icone(tester).icon);
      }
      expect(textes, hasLength(3));
      expect(icones, hasLength(3));
    });

    testWidgets('bornes de l’issue : 39 faible, 40 et 70 moyens, 71 élevé', (tester) async {
      const bornes = {
        39: Icons.signal_cellular_alt_1_bar_rounded,
        40: Icons.signal_cellular_alt_2_bar_rounded,
        70: Icons.signal_cellular_alt_2_bar_rounded,
        71: Icons.signal_cellular_alt_rounded,
      };
      for (final MapEntry(key: score, value: attendue) in bornes.entries) {
        await monter(tester, ApercuTrustScore.calcule(score));
        expect(icone(tester).icon, attendue, reason: '$score');
      }
    });
  });

  group('pas encore de score (nouveau prestataire)', () {
    testWidgets('dit honnêtement : ni 0, ni niveau, ni couleur de jugement', (tester) async {
      final theme = buildTheme();
      await monter(tester, const ApercuTrustScore.nonCalcule(), theme: theme);

      expect(find.text('Pas encore de score'), findsOneWidget);
      expect(find.textContaining('/100'), findsNothing);
      expect(find.textContaining('Confiance'), findsNothing);
      expect(icone(tester).icon, Icons.hourglass_empty_rounded);
      expect(fond(tester), theme.colorScheme.surfaceContainerHighest);
      expect(icone(tester).color, theme.colorScheme.onSurface);
      expect(couleurDuTexte(tester, texteDuBadge()), theme.colorScheme.onSurface);
    });
  });

  group('lecteurs d’écran', () {
    for (final attendu in _parNiveau) {
      testWidgets('score ${attendu.score} : score et niveau annoncés en une phrase', (tester) async {
        final poignee = tester.ensureSemantics();
        await monter(tester, ApercuTrustScore.calcule(attendu.score));

        expect(find.bySemanticsLabel(attendu.semantique), findsOneWidget);
        expect(find.bySemanticsLabel(attendu.texte), findsNothing, reason: 'pas de « 85/100 » lu tel quel');
        poignee.dispose();
      });
    }

    testWidgets('sans score : « pas encore de score »', (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester, const ApercuTrustScore.nonCalcule());

      expect(find.bySemanticsLabel('Score de confiance : pas encore de score'), findsOneWidget);
      poignee.dispose();
    });
  });

  group('couleurs : jetons du thème, lisibles (WCAG AA)', () {
    for (final (nom, fabriqueTheme) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
      for (final attendu in _parNiveau) {
        testWidgets('thème $nom, score ${attendu.score} : fond et contenu du statut, texte ≥ 4,5:1',
            (tester) async {
          final theme = fabriqueTheme();
          await monter(tester, ApercuTrustScore.calcule(attendu.score), theme: theme);
          final (fondAttendu, contenuAttendu) = attendu.couleurs(CouleursStatut.de(theme));

          expect(fond(tester), fondAttendu);
          expect(icone(tester).color, contenuAttendu);
          expect(couleurDuTexte(tester, texteDuBadge()), contenuAttendu);
          expect(contraste(couleurDuTexte(tester, texteDuBadge()), fond(tester)), greaterThanOrEqualTo(4.5));
          expect(contraste(icone(tester).color!, fond(tester)), greaterThanOrEqualTo(3));
        });
      }

      testWidgets('thème $nom, sans score : texte ≥ 4,5:1', (tester) async {
        await monter(tester, const ApercuTrustScore.nonCalcule(), theme: fabriqueTheme());

        expect(contraste(couleurDuTexte(tester, texteDuBadge()), fond(tester)), greaterThanOrEqualTo(4.5));
        expect(contraste(icone(tester).color!, fond(tester)), greaterThanOrEqualTo(3));
      });

      testWidgets('thème $nom : contraste mesuré sur le rendu (textContrastGuideline)', (tester) async {
        final poignee = tester.ensureSemantics();
        for (final apercu in [
          for (final attendu in _parNiveau) ApercuTrustScore.calcule(attendu.score),
          const ApercuTrustScore.nonCalcule(),
        ]) {
          await monter(tester, apercu, theme: fabriqueTheme());
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }
        poignee.dispose();
      });
    }

    testWidgets('thème sans jetons de statut : ceux de sa luminosité', (tester) async {
      await monter(tester, ApercuTrustScore.calcule(85), theme: ThemeData(brightness: Brightness.dark));

      expect(fond(tester), CouleursStatut.sombre.fondSucces);
      expect(icone(tester).color, CouleursStatut.sombre.contenuSucces);
    });
  });

  group('mise en page', () {
    testWidgets('texte agrandi (× 2) dans un espace étroit : le libellé passe à la ligne, sans débordement',
        (tester) async {
      await monter(tester, ApercuTrustScore.calcule(85), echelleTexte: 2, largeur: 200);

      expect(tester.takeException(), isNull);
      expect(find.text('Confiance élevée · 85/100'), findsOneWidget);
      expect(tester.getSize(find.byType(BadgeTrustScore)).width, lessThanOrEqualTo(200 - 32));
    });

    testWidgets('dans une ligne libre, le badge prend la place de son contenu, pas toute la ligne',
        (tester) async {
      // Large écran : la police de test (1 em par caractère) donne un libellé d'environ 340 dp.
      await monter(tester, ApercuTrustScore.calcule(85), largeur: 800);

      final largeurTexte = tester.getSize(texteDuBadge()).width;
      final largeurBadge = tester.getSize(find.byType(BadgeTrustScore)).width;
      expect(largeurBadge, lessThan(800 - 32));
      expect(largeurBadge, lessThanOrEqualTo(largeurTexte + 16 + 6 + 2 * 10), reason: 'icône, espace, marges');
    });
  });
}
