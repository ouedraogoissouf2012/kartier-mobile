import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/theme/couleurs_mise_en_avant.dart';
import 'package:kartier_mobile/features/services/domain/entities/pertinence_matching.dart';
import 'package:kartier_mobile/features/services/domain/entities/service_offert.dart';
import 'package:kartier_mobile/features/services/presentation/pertinence/badge_meilleure_correspondance.dart';
import 'package:kartier_mobile/features/services/presentation/pertinence/bouton_pertinence.dart';
import 'package:kartier_mobile/features/services/presentation/pertinence/explication_pertinence.dart';
import 'package:kartier_mobile/features/services/presentation/pertinence/libelles_pertinence.dart';
import 'package:kartier_mobile/main.dart';

import '../../../helpers/accessibilite.dart';
import '../fakes/pertinences_exemples.dart';

const _delai = Timeout(Duration(seconds: 60));

final _note = serviceTrouve('note', pertinence: pertinenceNote, distanceKm: 1.25);
final _nouveau = serviceTrouve('nouveau', pertinence: pertinenceNouveau, distanceKm: 0.5);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> monter(
    WidgetTester tester,
    Widget enfant, {
    ThemeData? theme,
    double echelleTexte = 1,
    double largeur = 360,
    double hauteur = 900,
  }) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = Size(largeur * 3, hauteur * 3);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? buildTheme(),
        builder: (context, contenu) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(echelleTexte)),
          child: contenu!,
        ),
        home: Scaffold(
          body: ListView(padding: const EdgeInsets.all(16), children: [enfant]),
        ),
      ),
    );
  }

  Finder bouton() => find.byType(BoutonPertinence);
  Finder explication() => find.byType(ExplicationPertinence);

  Future<void> ouvrir(WidgetTester tester) async {
    await tester.tap(bouton());
    await tester.pumpAndSettle();
    expect(explication(), findsOneWidget);
  }

  Widget boutonDe(ServiceOffert service, {bool meilleure = false}) =>
      BoutonPertinence(service: service, pertinence: service.pertinence!, meilleureCorrespondance: meilleure);

  group('badge « Meilleure correspondance »', () {
    testWidgets('texte et icône décorative (non lue)', (tester) async {
      await monter(tester, const BadgeMeilleureCorrespondance());

      expect(find.text('Meilleure correspondance'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(ExcludeSemantics), matching: find.byType(Icon)),
        findsOneWidget,
      );
    }, timeout: _delai);

    for (final (nom, fabrique, jetons) in [
      ('clair', buildTheme, CouleursMiseEnAvant.clair),
      ('sombre', buildDarkTheme, CouleursMiseEnAvant.sombre),
    ]) {
      testWidgets('thème $nom : jetons « mise en avant », texte et icône lisibles (≥ 4,5:1)', (tester) async {
        await monter(tester, const BadgeMeilleureCorrespondance(), theme: fabrique());

        final fond = (tester
                .widget<DecoratedBox>(
                    find.descendant(of: find.byType(BadgeMeilleureCorrespondance), matching: find.byType(DecoratedBox)))
                .decoration as BoxDecoration)
            .color!;
        final texte = couleurDuTexte(tester, find.text('Meilleure correspondance'));
        final icone = tester.widget<Icon>(find.byType(Icon)).color!;
        expect(fond, jetons.fond);
        expect(texte, jetons.contenu);
        expect(icone, jetons.contenu);
        expect(contraste(texte, fond), greaterThanOrEqualTo(4.5));
      }, timeout: _delai);
    }

    testWidgets('texte agrandi × 2 sur 320 dp : passe à la ligne, aucun débordement', (tester) async {
      await monter(tester, const BadgeMeilleureCorrespondance(), largeur: 320, echelleTexte: 2);

      expect(tester.takeException(), isNull);
      expect(tester.getTopRight(find.byType(BadgeMeilleureCorrespondance)).dx, lessThanOrEqualTo(320 - 16));
    }, timeout: _delai);
  });

  group('bouton « Pertinence » de la carte', () {
    testWidgets('affiche la pertinence arrondie, avec l’icône d’information', (tester) async {
      await monter(tester, boutonDe(_note));

      expect(find.text('Pertinence 71/100'), findsOneWidget);
      expect(find.descendant(of: bouton(), matching: find.byIcon(Icons.info_outline_rounded)), findsOneWidget);
    }, timeout: _delai);

    testWidgets('lecteur d’écran : un bouton, « sur 100 », et ce qu’il ouvre ; activable par le lecteur',
        (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester, boutonDe(_note));

      expect(
        tester.getSemantics(find.bySemanticsLabel('Pertinence : 71 sur 100. Pourquoi ce classement ?')),
        containsSemantics(isButton: true, hasTapAction: true, isEnabled: true),
      );
      tester.semantics.tap(find.semantics.byLabel('Pertinence : 71 sur 100. Pourquoi ce classement ?'));
      await tester.pumpAndSettle();
      expect(explication(), findsOneWidget);
      poignee.dispose();
    }, timeout: _delai);

    testWidgets('cible tactile ≥ 48 dp et nommée (directives Android)', (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester, boutonDe(_note));

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      poignee.dispose();
    }, timeout: _delai);

    for (final (nom, fabrique) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
      testWidgets('thème $nom : texte et icône lisibles sur le fond du bouton (≥ 4,5:1)', (tester) async {
        final theme = fabrique();
        await monter(tester, boutonDe(_note), theme: theme);

        final materiel = tester.widget<Material>(find.descendant(of: bouton(), matching: find.byType(Material)).first);
        final fond = materiel.color!;
        final texte = couleurDuTexte(tester, find.text('Pertinence 71/100'));
        expect(fond, theme.colorScheme.surfaceContainerHighest);
        expect(texte, theme.colorScheme.onSurface);
        expect(contraste(texte, fond), greaterThanOrEqualTo(4.5));
        final icone = IconTheme.of(tester.element(find.byIcon(Icons.info_outline_rounded))).color!;
        expect(contraste(icone, fond), greaterThanOrEqualTo(4.5));
      }, timeout: _delai);
    }

    testWidgets('texte agrandi × 2 sur 320 dp : le libellé passe à la ligne, aucun débordement', (tester) async {
      await monter(tester, boutonDe(_note), largeur: 320, echelleTexte: 2);

      expect(tester.takeException(), isNull);
      expect(tester.getTopRight(bouton()).dx, lessThanOrEqualTo(320 - 16));
    }, timeout: _delai);
  });

  group('explication de la pertinence (feuille ouverte par le bouton)', () {
    testWidgets('titre (en-tête), pertinence, introduction, départage', (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester, boutonDe(_note));
      await ouvrir(tester);

      expect(
        tester.getSemantics(find.text('Pourquoi ce classement ?')),
        containsSemantics(isHeader: true),
      );
      expect(find.text('Pertinence : 71 / 100'), findsOneWidget);
      expect(find.bySemanticsLabel('Pertinence : 71 sur 100'), findsOneWidget);
      expect(find.text(LibellesPertinence.introduction), findsOneWidget);
      expect(find.text(LibellesPertinence.departage), findsOneWidget);
      poignee.dispose();
    }, timeout: _delai);

    testWidgets('chaque critère, dans l’ordre du serveur : nom, fait mesuré, points', (tester) async {
      await monter(tester, boutonDe(_note));
      await ouvrir(tester);

      final noms = ['Proximité', 'Trust Score', 'Disponibilité', 'Historique avec vous'];
      final faits = ['1,3 km (rayon de 5 km)', '85 / 100', '1 demande en cours', '2 prestations réussies avec vous'];
      final points = ['26,3 pts sur 35', '21,3 pts sur 25', '10,0 pts sur 20', '13,3 pts sur 20'];
      for (final textes in [noms, faits, points]) {
        final hauteurs = [for (final t in textes) tester.getTopLeft(find.text(t)).dy];
        expect(hauteurs, orderedEquals([...hauteurs]..sort()), reason: '$textes');
      }
      // Chaque fait est sous son critère, et avant le critère suivant.
      for (var i = 0; i < noms.length; i++) {
        expect(tester.getTopLeft(find.text(faits[i])).dy, greaterThan(tester.getTopLeft(find.text(noms[i])).dy));
        if (i + 1 < noms.length) {
          expect(tester.getTopLeft(find.text(faits[i])).dy, lessThan(tester.getTopLeft(find.text(noms[i + 1])).dy));
        }
      }
    }, timeout: _delai);

    // Écran large : la police de test donne 1 em à chaque caractère (voir NOTES), le nom et les points
    // ne tiendraient pas sur une même ligne à 360 dp.
    testWidgets('points alignés à droite de leur critère, sur la même ligne', (tester) async {
      await monter(tester, boutonDe(_note), largeur: 800);
      await ouvrir(tester);

      final ligne = find.ancestor(of: find.text('Proximité'), matching: find.byType(DecoratedBox)).first;
      final points = find.text('26,3 pts sur 35');
      expect(tester.getTopRight(points).dx, closeTo(tester.getTopRight(ligne).dx - 12, 0.5));
      expect(tester.getCenter(points).dy, closeTo(tester.getCenter(find.text('Proximité')).dy, 4));
      expect(tester.getTopLeft(find.text('Proximité')).dx, closeTo(tester.getTopLeft(ligne).dx + 12, 0.5));
    }, timeout: _delai);

    testWidgets('ordre du serveur, même inhabituel : jamais retrié', (tester) async {
      final inverse = serviceTrouve(
        'inverse',
        pertinence: PertinenceMatching(
          score: pertinenceNote.score,
          rayonKm: pertinenceNote.rayonKm,
          trustScore: pertinenceNote.trustScore,
          demandesEnCours: pertinenceNote.demandesEnCours,
          collaborations: pertinenceNote.collaborations,
          mesures: pertinenceNote.mesures.reversed.toList(),
        ),
      );
      await monter(tester, boutonDe(inverse));
      await ouvrir(tester);

      expect(
        tester.getTopLeft(find.text('Historique avec vous')).dy,
        lessThan(tester.getTopLeft(find.text('Proximité')).dy),
      );
    }, timeout: _delai);

    testWidgets('Trust Score pas encore calculé : dit, en italique (valeur neutre)', (tester) async {
      await monter(tester, boutonDe(_nouveau));
      await ouvrir(tester);

      final neutre = tester.widget<Text>(find.text('Pas encore calculé : valeur neutre'));
      expect(neutre.style?.fontStyle, FontStyle.italic);
      final mesure = tester.widget<Text>(find.text('500 m (rayon de 5 km)'));
      expect(mesure.style?.fontStyle, isNot(FontStyle.italic));
      expect(find.text('12,5 pts sur 25'), findsOneWidget);
    }, timeout: _delai);

    testWidgets('critère inconnu : « Autre critère » et ses points, sans fait inventé', (tester) async {
      final avecInconnu = serviceTrouve(
        'inconnu',
        pertinence: PertinenceMatching(
          score: 70,
          rayonKm: 5,
          trustScore: 85,
          demandesEnCours: 1,
          collaborations: 2,
          mesures: [...pertinenceNote.mesures, const MesureCritereMatching(critere: null, poids: 10, valeur: 40)],
        ),
      );
      final poignee = tester.ensureSemantics();
      await monter(tester, boutonDe(avecInconnu));
      await ouvrir(tester);

      expect(find.text('Autre critère'), findsOneWidget);
      expect(find.text('4,0 pts sur 10'), findsOneWidget);
      expect(find.bySemanticsLabel('Autre critère. 4,0 points sur 10'), findsOneWidget);
      poignee.dispose();
    }, timeout: _delai);

    testWidgets('lecteur d’écran : une ligne = un nœud, critère, fait et points en toutes lettres', (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester, boutonDe(_note));
      await ouvrir(tester);

      for (final libelle in [
        'Proximité : 1,3 km (rayon de 5 km). 26,3 points sur 35',
        'Trust Score : 85 sur 100. 21,3 points sur 25',
        'Disponibilité : 1 demande en cours. 10,0 points sur 20',
        'Historique avec vous : 2 prestations réussies avec vous. 13,3 points sur 20',
      ]) {
        expect(find.bySemanticsLabel(libelle), findsOneWidget, reason: libelle);
      }
      poignee.dispose();
    }, timeout: _delai);

    testWidgets('meilleure correspondance : ce que veut dire la distinction', (tester) async {
      await monter(tester, boutonDe(_note, meilleure: true));
      await ouvrir(tester);

      expect(find.text(LibellesPertinence.sensMeilleureCorrespondance), findsOneWidget);
      expect(find.descendant(of: explication(), matching: find.byType(BadgeMeilleureCorrespondance)), findsNothing);
    }, timeout: _delai);

    testWidgets('hors des trois premiers : rien n’en est dit', (tester) async {
      await monter(tester, boutonDe(_note));
      await ouvrir(tester);

      expect(find.text(LibellesPertinence.sensMeilleureCorrespondance), findsNothing);
    }, timeout: _delai);

    testWidgets('« Fermer » referme la feuille', (tester) async {
      await monter(tester, boutonDe(_note));
      await ouvrir(tester);

      await tester.tap(find.widgetWithText(TextButton, 'Fermer'));
      await tester.pumpAndSettle();

      expect(explication(), findsNothing);
      expect(bouton(), findsOneWidget);
    }, timeout: _delai);

    for (final (nom, fabrique) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
      testWidgets('thème $nom : chaque texte de la feuille lisible sur son fond (≥ 4,5:1)', (tester) async {
        final theme = fabrique();
        await monter(tester, boutonDe(_nouveau, meilleure: true), theme: theme);
        await ouvrir(tester);

        final feuille = tester.widget<Material>(
          find.descendant(of: find.byType(BottomSheet), matching: find.byType(Material)).first,
        );
        final fondFeuille = feuille.color!;
        for (final texte in [
          'Pourquoi ce classement ?',
          'Pertinence : 64 / 100',
          LibellesPertinence.sensMeilleureCorrespondance,
          LibellesPertinence.introduction,
          LibellesPertinence.departage,
          'Fermer',
        ]) {
          expect(contraste(couleurDuTexte(tester, find.text(texte)), fondFeuille), greaterThanOrEqualTo(4.5),
              reason: texte);
        }
        final fondLigne = theme.colorScheme.surfaceContainerHighest;
        for (final texte in ['Proximité', '500 m (rayon de 5 km)', '31,5 pts sur 35', 'Pas encore calculé : valeur neutre']) {
          expect(contraste(couleurDuTexte(tester, find.text(texte)), fondLigne), greaterThanOrEqualTo(4.5),
              reason: texte);
        }
        final ligne = find.ancestor(of: find.text('Proximité'), matching: find.byType(DecoratedBox)).first;
        expect((tester.widget<DecoratedBox>(ligne).decoration as BoxDecoration).color, fondLigne);
      }, timeout: _delai);
    }

    testWidgets('texte agrandi × 2 sur 320 dp : tout tient (défilement), aucun débordement', (tester) async {
      await monter(tester, boutonDe(_note, meilleure: true), largeur: 320, hauteur: 640, echelleTexte: 2);
      await ouvrir(tester);

      expect(tester.takeException(), isNull);
      final dernier = find.widgetWithText(TextButton, 'Fermer');
      await tester.scrollUntilVisible(dernier, 200, scrollable: find.descendant(of: explication(), matching: find.byType(Scrollable)));
      expect(tester.takeException(), isNull);
      expect(tester.getBottomRight(find.text('13,3 pts sur 20')).dx, lessThanOrEqualTo(320));
    }, timeout: _delai);
  });
}
