import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/features/services/domain/entities/service_offert.dart';
import 'package:kartier_mobile/features/services/presentation/widgets/service_card.dart';
import 'package:kartier_mobile/features/trust_score/domain/entities/apercu_trust_score.dart';
import 'package:kartier_mobile/features/trust_score/presentation/widgets/badge_trust_score.dart';
import 'package:kartier_mobile/main.dart';

import '../../../helpers/accessibilite.dart';

ServiceOffert _service({ApercuTrustScore? trustScore}) => ServiceOffert(
      id: 's-1',
      prestataireId: 'p-1',
      prestataireNom: 'Yao Plomberie',
      categorie: CategorieService.plomberie,
      titre: 'Réparation de fuite',
      tarif: 15000,
      disponible: true,
      distanceKm: 1.25,
      prestataireVerifie: true,
      prestataireTrustScore: trustScore,
    );

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late int touchers;

  setUp(() => touchers = 0);

  Future<void> monter(
    WidgetTester tester,
    ServiceOffert service, {
    ThemeData? theme,
    double echelleTexte = 1,
    double largeur = 360,
  }) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = Size(largeur * 3, 900 * 3);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? buildTheme(),
        builder: (context, enfant) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(echelleTexte)),
          child: enfant!,
        ),
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [ServiceCard(service: service, onTap: () => touchers++)],
          ),
        ),
      ),
    );
  }

  Finder badge() => find.byType(BadgeTrustScore);

  group('badge du Trust Score sur la carte (#10)', () {
    testWidgets('score calculé : niveau et score, sous le nom du prestataire', (tester) async {
      await monter(tester, _service(trustScore: ApercuTrustScore.calcule(85)));

      expect(badge(), findsOneWidget);
      expect(find.descendant(of: badge(), matching: find.text('Confiance élevée · 85/100')), findsOneWidget);
      expect(tester.getTopLeft(badge()).dy, greaterThan(tester.getBottomLeft(find.text('Yao Plomberie')).dy));
    });

    testWidgets('score faible : son niveau, jamais arrondi vers le haut', (tester) async {
      await monter(tester, _service(trustScore: ApercuTrustScore.calcule(39)));

      expect(find.text('Confiance faible · 39/100'), findsOneWidget);
    });

    testWidgets('pas encore de score : dit honnêtement, ni 0 ni niveau', (tester) async {
      await monter(tester, _service(trustScore: const ApercuTrustScore.nonCalcule()));

      expect(find.descendant(of: badge(), matching: find.text('Pas encore de score')), findsOneWidget);
      expect(find.textContaining('/100'), findsNothing);
      expect(find.textContaining('Confiance'), findsNothing);
    });

    testWidgets('score inconnu (résultat sans détail) : aucun badge', (tester) async {
      await monter(tester, _service());

      expect(badge(), findsNothing);
      expect(find.text('Yao Plomberie'), findsOneWidget);
    });

    testWidgets('toucher le badge ouvre la carte comme ailleurs (aucune action propre)', (tester) async {
      await monter(tester, _service(trustScore: ApercuTrustScore.calcule(85)));

      await tester.tap(badge());
      expect(touchers, 1);
    });

    testWidgets('lecteur d’écran : la carte, lue d’un bloc, annonce le score « sur 100 » et le niveau',
        (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester, _service(trustScore: ApercuTrustScore.calcule(55)));

      // La carte entière est la cible du toucher : ses textes forment un seul nœud.
      final libelle = tester.getSemantics(badge()).label;
      expect(libelle, contains('Yao Plomberie'));
      expect(libelle, contains('Score de confiance : 55 sur 100, confiance moyenne'));
      expect(libelle, isNot(contains('55/100')));
      poignee.dispose();
    });

    for (final (nom, fabriqueTheme) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
      testWidgets('thème $nom : badge lisible sur son fond (≥ 4,5:1)', (tester) async {
        for (final apercu in [
          ApercuTrustScore.calcule(12),
          ApercuTrustScore.calcule(55),
          ApercuTrustScore.calcule(85),
          const ApercuTrustScore.nonCalcule(),
        ]) {
          await monter(tester, _service(trustScore: apercu), theme: fabriqueTheme());
          final fond = (tester
                  .widget<DecoratedBox>(find.descendant(of: badge(), matching: find.byType(DecoratedBox)))
                  .decoration as BoxDecoration)
              .color!;
          final texte = couleurDuTexte(tester, find.descendant(of: badge(), matching: find.byType(Text)));
          expect(contraste(texte, fond), greaterThanOrEqualTo(4.5), reason: '${apercu.score}');
        }
      });
    }

    // Texte agrandi : le badge passe à la ligne sans déborder (badge_trust_score_test). La carte
    // elle-même déborde déjà à × 2 sans lui (en-tête catégorie / distance et ligne prestataire /
    // tarif, service_card.dart) : défaut antérieur, signalé hors de cette issue.
    testWidgets('écran étroit (320 dp) : le badge tient dans la carte, aucun débordement', (tester) async {
      await monter(tester, _service(trustScore: ApercuTrustScore.calcule(85)), largeur: 320);

      expect(tester.takeException(), isNull);
      expect(tester.getTopRight(badge()).dx, lessThanOrEqualTo(tester.getTopRight(find.byType(ServiceCard)).dx));
    });
  });
}
