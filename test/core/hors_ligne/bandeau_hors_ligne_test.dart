import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/hors_ligne/bandeau_hors_ligne.dart';
import 'package:kartier_mobile/core/hors_ligne/lecture.dart';
import 'package:kartier_mobile/main.dart';

import '../../helpers/accessibilite.dart';

final _copie = DuCache(enregistreLe: DateTime(2026, 12, 26, 14, 5), cause: CauseIndisponibilite.horsLigne);

Future<void> _monter(WidgetTester tester, Widget bandeau, {ThemeData Function() theme = buildTheme}) =>
    tester.pumpWidget(MaterialApp(theme: theme(), home: Scaffold(body: Column(children: [bandeau]))));

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('LibellesHorsLigne', () {
    test('date et heure de la copie, à l’heure de l’appareil', () {
      expect(LibellesHorsLigne.donneesDu(DateTime(2026, 12, 26, 14, 5)), 'données du 26/12/2026 à 14:05');
      expect(LibellesHorsLigne.donneesDu(DateTime(2027, 1, 2, 8, 0)), 'données du 02/01/2027 à 08:00');
    });

    test('un instant UTC est affiché à l’heure locale de l’appareil', () {
      final instant = DateTime.utc(2026, 12, 26, 14, 5);

      expect(LibellesHorsLigne.donneesDu(instant), LibellesHorsLigne.donneesDu(instant.toLocal()));
    });

    test('titre selon la cause', () {
      expect(LibellesHorsLigne.titre(CauseIndisponibilite.horsLigne), 'Hors ligne');
      expect(LibellesHorsLigne.titre(CauseIndisponibilite.serveurIndisponible), 'Serveur indisponible');
    });
  });

  testWidgets('affiche « Hors ligne · données du … » ; « Actualiser » relit', (tester) async {
    var actualisations = 0;

    await _monter(tester, BandeauHorsLigne(copie: _copie, onActualiser: () => actualisations++));
    await tester.tap(find.text('Actualiser'));

    expect(find.text('Hors ligne · données du 26/12/2026 à 14:05'), findsOneWidget);
    expect(actualisations, 1);
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('serveur indisponible : le dit', (tester) async {
    await _monter(
      tester,
      BandeauHorsLigne(
        copie: DuCache(enregistreLe: DateTime(2026, 12, 26, 14, 5), cause: CauseIndisponibilite.serveurIndisponible),
      ),
    );

    expect(find.text('Serveur indisponible · données du 26/12/2026 à 14:05'), findsOneWidget);
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('sans action : pas de bouton', (tester) async {
    await _monter(tester, BandeauHorsLigne(copie: _copie));

    expect(find.text('Actualiser'), findsNothing);
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('annoncé au lecteur d’écran (zone live), icône décorative muette', (tester) async {
    final semantique = tester.ensureSemantics();

    await _monter(tester, BandeauHorsLigne(copie: _copie, onActualiser: () {}));

    expect(
      tester.getSemantics(find.text('Hors ligne · données du 26/12/2026 à 14:05')),
      containsSemantics(label: 'Hors ligne · données du 26/12/2026 à 14:05', isLiveRegion: true),
    );
    expect(find.bySemanticsLabel(RegExp('cloud')), findsNothing);
    semantique.dispose();
  }, timeout: const Timeout(Duration(seconds: 30)));

  for (final (nom, theme) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
    testWidgets('thème $nom : texte et bouton lisibles (AA, 4,5:1) sur le fond « attention »', (tester) async {
      await _monter(tester, BandeauHorsLigne(copie: _copie, onActualiser: () {}), theme: theme);

      final fond = tester
          .widget<Material>(find.ancestor(of: find.byType(Row), matching: find.byType(Material)).first)
          .color!;
      expect(contraste(couleurDuTexte(tester, find.text('Hors ligne · données du 26/12/2026 à 14:05')), fond),
          greaterThanOrEqualTo(4.5));
      expect(contraste(couleurDuTexte(tester, find.text('Actualiser')), fond), greaterThanOrEqualTo(4.5));
    }, timeout: const Timeout(Duration(seconds: 30)));
  }
}
