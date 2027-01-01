import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/features/services/domain/entities/pertinence_matching.dart';
import 'package:kartier_mobile/features/services/domain/entities/service_offert.dart';
import 'package:kartier_mobile/features/services/presentation/pertinence/badge_meilleure_correspondance.dart';
import 'package:kartier_mobile/features/services/presentation/pertinence/bouton_pertinence.dart';
import 'package:kartier_mobile/features/services/presentation/pertinence/explication_pertinence.dart';
import 'package:kartier_mobile/features/services/presentation/widgets/service_card.dart';
import 'package:kartier_mobile/features/trust_score/domain/entities/apercu_trust_score.dart';
import 'package:kartier_mobile/features/trust_score/presentation/widgets/badge_trust_score.dart';
import 'package:kartier_mobile/main.dart';

import '../../../helpers/accessibilite.dart';
import '../fakes/pertinences_exemples.dart';

ServiceOffert _service({ApercuTrustScore? trustScore, PertinenceMatching? pertinence}) => ServiceOffert(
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
      pertinence: pertinence,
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
    int? rang,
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
            children: [ServiceCard(service: service, rang: rang, onTap: () => touchers++)],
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

  group('pertinence sur la carte (#17)', () {
    const delai = Timeout(Duration(seconds: 60));
    Finder badgeMeilleure() => find.byType(BadgeMeilleureCorrespondance);
    Finder boutonPertinence() => find.byType(BoutonPertinence);

    for (final rang in [1, 2, 3]) {
      testWidgets('rang $rang : badge « Meilleure correspondance » en tête de la carte, au-dessus du titre',
          (tester) async {
        await monter(tester, _service(pertinence: pertinenceNote), rang: rang);

        expect(badgeMeilleure(), findsOneWidget);
        expect(
          tester.getBottomLeft(badgeMeilleure()).dy,
          lessThanOrEqualTo(tester.getTopLeft(find.text('Réparation de fuite')).dy),
        );
      }, timeout: delai);
    }

    testWidgets('rang 4 : pas de badge, la pertinence reste consultable', (tester) async {
      await monter(tester, _service(pertinence: pertinenceNote), rang: 4);

      expect(badgeMeilleure(), findsNothing);
      expect(boutonPertinence(), findsOneWidget);
    }, timeout: delai);

    testWidgets('hors d’une liste classée (fiche d’un repère de la carte) : pas de badge', (tester) async {
      await monter(tester, _service(pertinence: pertinenceNote));

      expect(badgeMeilleure(), findsNothing);
      expect(boutonPertinence(), findsOneWidget);
    }, timeout: delai);

    testWidgets('sans pertinence lisible : ni badge (même premier), ni bouton, la carte reste complète',
        (tester) async {
      await monter(tester, _service(trustScore: ApercuTrustScore.calcule(85)), rang: 1);

      expect(badgeMeilleure(), findsNothing);
      expect(boutonPertinence(), findsNothing);
      expect(badge(), findsOneWidget);
      expect(find.text('Réparation de fuite'), findsOneWidget);
    }, timeout: delai);

    // Écran large : la police de test donne 1 em à chaque caractère (voir NOTES), le badge et le
    // bouton ne tiendraient pas sur une même ligne à 360 dp.
    testWidgets('bouton à côté du badge Trust Score, sous le prestataire', (tester) async {
      await monter(
        tester,
        _service(trustScore: ApercuTrustScore.calcule(85), pertinence: pertinenceNote),
        rang: 1,
        largeur: 800,
      );

      expect(find.text('Pertinence 71/100'), findsOneWidget);
      expect(tester.getTopLeft(boutonPertinence()).dy, greaterThan(tester.getBottomLeft(find.text('Yao Plomberie')).dy));
      expect(tester.getCenter(boutonPertinence()).dy, closeTo(tester.getCenter(badge()).dy, 12));
      expect(tester.getTopLeft(boutonPertinence()).dx, greaterThan(tester.getTopRight(badge()).dx));
    }, timeout: delai);

    testWidgets('sans Trust Score : le bouton seul', (tester) async {
      await monter(tester, _service(pertinence: pertinenceNouveau), rang: 2);

      expect(badge(), findsNothing);
      expect(find.text('Pertinence 64/100'), findsOneWidget);
    }, timeout: delai);

    testWidgets('toucher le bouton ouvre l’explication, sans ouvrir le profil', (tester) async {
      await monter(tester, _service(pertinence: pertinenceNote), rang: 1);

      await tester.tap(boutonPertinence());
      await tester.pumpAndSettle();

      expect(find.byType(ExplicationPertinence), findsOneWidget);
      expect(find.text(LibellesPertinenceAttendus.sens), findsOneWidget);
      expect(touchers, 0);
    }, timeout: delai);

    testWidgets('rang 4 : l’explication ne prétend pas à la distinction', (tester) async {
      await monter(tester, _service(pertinence: pertinenceNote), rang: 4);

      await tester.tap(boutonPertinence());
      await tester.pumpAndSettle();

      expect(find.text(LibellesPertinenceAttendus.sens), findsNothing);
    }, timeout: delai);

    testWidgets('toucher la carte ailleurs (titre, badge) ouvre toujours le profil', (tester) async {
      await monter(tester, _service(pertinence: pertinenceNote), rang: 1);

      await tester.tap(find.text('Réparation de fuite'));
      await tester.tap(badgeMeilleure());
      expect(touchers, 2);
    }, timeout: delai);

    testWidgets('lecteur d’écran : la distinction est lue avec la carte, le bouton est un nœud à part',
        (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester, _service(pertinence: pertinenceNote), rang: 1);

      final carte = tester.getSemantics(find.text('Réparation de fuite')).label;
      expect(carte, contains('Meilleure correspondance'));
      expect(carte, isNot(contains('Pertinence')));
      expect(
        tester.getSemantics(find.bySemanticsLabel('Pertinence : 71 sur 100. Pourquoi ce classement ?')),
        containsSemantics(isButton: true),
      );
      poignee.dispose();
    }, timeout: delai);

    testWidgets('écran étroit (320 dp) : badge et bouton tiennent dans la carte', (tester) async {
      await monter(
        tester,
        _service(trustScore: ApercuTrustScore.calcule(85), pertinence: pertinenceNote),
        rang: 1,
        largeur: 320,
      );

      expect(tester.takeException(), isNull);
      final droiteCarte = tester.getTopRight(find.byType(ServiceCard)).dx;
      expect(tester.getTopRight(badgeMeilleure()).dx, lessThanOrEqualTo(droiteCarte));
      expect(tester.getTopRight(boutonPertinence()).dx, lessThanOrEqualTo(droiteCarte));
    }, timeout: delai);
  });
}

/// Textes attendus, écrits en clair pour que le test ne recopie pas le code testé.
abstract final class LibellesPertinenceAttendus {
  static const sens = 'Meilleure correspondance : l’un des 3 résultats les plus pertinents de votre recherche.';
}
