import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/configuration/configuration_serveur.dart';
import 'package:kartier_mobile/core/configuration/configuration_serveur_invalide.dart';
import 'package:kartier_mobile/core/configuration/demarrage_configuration.dart';
import 'package:kartier_mobile/core/configuration/ecran_configuration_invalide.dart';
import 'package:kartier_mobile/core/configuration/mode_compilation.dart';

ConfigurationServeurInvalide _refusHttpEnProduction() {
  try {
    ConfigurationServeur.depuis('http://api.example.org', mode: ModeCompilation.release);
  } on ConfigurationServeurInvalide catch (erreur) {
    return erreur;
  }
  throw StateError('HTTP accepté en release');
}

void main() {
  group('configurationAuDemarrage', () {
    late List<FlutterErrorDetails> signalees;
    late FlutterExceptionHandler? gestionnaireDOrigine;

    setUp(() {
      signalees = [];
      gestionnaireDOrigine = FlutterError.onError;
      FlutterError.onError = signalees.add;
    });

    tearDown(() => FlutterError.onError = gestionnaireDOrigine);

    test('configuration valide : rendue telle quelle, aucun écran d’erreur, rien de signalé', () {
      final attendue = ConfigurationServeur.depuis('https://api.example.org', mode: ModeCompilation.release);
      final affiches = <Widget>[];

      final obtenue = configurationAuDemarrage(lire: () => attendue, afficher: affiches.add);

      expect(obtenue, same(attendue));
      expect(affiches, isEmpty);
      expect(signalees, isEmpty);
    });

    test('configuration invalide : démarrage arrêté (null), écran explicatif affiché, erreur signalée au journal', () {
      final erreur = _refusHttpEnProduction();
      final affiches = <Widget>[];

      final obtenue = configurationAuDemarrage(lire: () => throw erreur, afficher: affiches.add);

      expect(obtenue, isNull);
      expect(affiches, hasLength(1));
      expect(affiches.single, isA<EcranConfigurationInvalide>().having((e) => e.erreur, 'erreur', same(erreur)));
      expect(signalees, hasLength(1));
      expect(signalees.single.exception, same(erreur));
      expect(signalees.single.stack, isNotNull);
      expect(signalees.single.library, 'configuration du serveur');
    });

    test('toute autre erreur n’est pas maquillée en configuration invalide : elle remonte', () {
      final affiches = <Widget>[];

      expect(
        () => configurationAuDemarrage(lire: () => throw StateError('bogue'), afficher: affiches.add),
        throwsStateError,
      );
      expect(affiches, isEmpty);
      expect(signalees, isEmpty);
    });
  });

  group('EcranConfigurationInvalide', () {
    testWidgets('dit que Kartier ne peut pas démarrer, pourquoi, et donne le détail technique', (tester) async {
      final erreur = _refusHttpEnProduction();

      await tester.pumpWidget(EcranConfigurationInvalide(erreur: erreur));

      expect(find.text('Kartier ne peut pas démarrer'), findsOneWidget);
      expect(find.textContaining('adresse du serveur'), findsWidgets);
      expect(find.text(erreur.message), findsOneWidget);
    });

    testWidgets('le titre est annoncé comme un titre par le lecteur d’écran', (tester) async {
      final poignee = tester.ensureSemantics();

      await tester.pumpWidget(EcranConfigurationInvalide(erreur: _refusHttpEnProduction()));

      expect(tester.getSemantics(find.text('Kartier ne peut pas démarrer')), containsSemantics(isHeader: true));
      poignee.dispose();
    });

    for (final luminosite in Brightness.values) {
      testWidgets('contraste du texte suffisant en thème ${luminosite.name}', (tester) async {
        final poignee = tester.ensureSemantics();
        tester.platformDispatcher.platformBrightnessTestValue = luminosite;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

        await tester.pumpWidget(EcranConfigurationInvalide(erreur: _refusHttpEnProduction()));

        await expectLater(tester, meetsGuideline(textContrastGuideline));
        poignee.dispose();
      });
    }

    testWidgets('long message sur un petit écran : aucun débordement (défilement)', (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final long = ConfigurationServeurInvalide(
        MotifConfigurationInvalide.malformee,
        'KARTIER_URL_SERVEUR ${'très long détail ' * 80} (README)',
      );

      await tester.pumpWidget(EcranConfigurationInvalide(erreur: long));

      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });
  });
}
