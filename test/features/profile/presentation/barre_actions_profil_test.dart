import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/features/profile/presentation/widgets/barre_actions_profil.dart';
import 'package:kartier_mobile/main.dart';

// Barre d'actions du profil public : pendant l'ouverture d'une conversation (#21), « Contacter »
// est inactif et montre une progression ; « Faire une demande » reste disponible.

void main() {
  late int appuisContacter;
  late int appuisDemander;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() {
    appuisContacter = 0;
    appuisDemander = 0;
  });

  Future<void> monter(WidgetTester tester, {required bool contactEnCours, ThemeData Function()? theme}) async {
    await tester.pumpWidget(MaterialApp(
      theme: (theme ?? buildTheme)(),
      home: Scaffold(
        bottomNavigationBar: BarreActionsProfil(
          onContacter: () => appuisContacter++,
          onDemander: () => appuisDemander++,
          contactEnCours: contactEnCours,
        ),
      ),
    ));
  }

  Finder bouton(String texte) => find.ancestor(
        of: find.text(texte),
        matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
      );

  bool actif(WidgetTester tester, String texte) => tester.widget<ButtonStyleButton>(bouton(texte)).enabled;

  Finder progression() => find.descendant(of: bouton('Contacter'), matching: find.byType(CircularProgressIndicator));

  testWidgets('par défaut : aucun contact en cours', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(bottomNavigationBar: BarreActionsProfil(onContacter: () {}, onDemander: () {})),
    ));

    expect(actif(tester, 'Contacter'), isTrue);
    expect(progression(), findsNothing);
  });

  testWidgets('au repos : « Contacter » actif, avec son icône, sans progression', (tester) async {
    await monter(tester, contactEnCours: false);

    expect(actif(tester, 'Contacter'), isTrue);
    expect(find.descendant(of: bouton('Contacter'), matching: find.byIcon(Icons.chat_bubble_outline_rounded)),
        findsOneWidget);
    expect(progression(), findsNothing);

    await tester.tap(find.text('Contacter'));
    expect(appuisContacter, 1);
  });

  testWidgets('contact en cours : « Contacter » inactif, progression à la place de l’icône, appui sans effet',
      (tester) async {
    await monter(tester, contactEnCours: true);

    expect(actif(tester, 'Contacter'), isFalse);
    expect(progression(), findsOneWidget);
    expect(find.descendant(of: bouton('Contacter'), matching: find.byIcon(Icons.chat_bubble_outline_rounded)),
        findsNothing);
    // Le libellé reste « Contacter » : le bouton ne change pas de nom sous le doigt.
    expect(find.text('Contacter'), findsOneWidget);

    await tester.tap(find.text('Contacter'), warnIfMissed: false);
    expect(appuisContacter, 0);
  });

  testWidgets('contact en cours : « Faire une demande » reste disponible', (tester) async {
    await monter(tester, contactEnCours: true);

    expect(actif(tester, 'Faire une demande'), isTrue);
    await tester.tap(find.text('Faire une demande'));
    expect(appuisDemander, 1);
  });

  testWidgets('contact en cours, annoncé aux lecteurs d’écran : bouton inactif, ouverture en cours', (tester) async {
    final poignee = tester.ensureSemantics();
    await monter(tester, contactEnCours: true);

    final noeud = tester.getSemantics(bouton('Contacter'));
    expect(noeud, containsSemantics(isButton: true, hasEnabledState: true, isEnabled: false));
    expect(noeud.label, contains('Contacter'));
    expect(noeud.label, contains('Ouverture de la conversation'));
    poignee.dispose();
  });

  for (final (nom, fabriqueTheme) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
    for (final enCours in [false, true]) {
      testWidgets('thème $nom, ${enCours ? 'contact en cours' : 'au repos'} : cibles ≥ 48 dp, libellées',
          (tester) async {
        final poignee = tester.ensureSemantics();
        await monter(tester, contactEnCours: enCours, theme: fabriqueTheme);

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        poignee.dispose();
      });
    }
  }
}
