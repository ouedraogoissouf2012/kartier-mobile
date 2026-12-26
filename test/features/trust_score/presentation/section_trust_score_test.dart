import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/trust_score/presentation/viewmodels/trust_score_cubit.dart';
import 'package:kartier_mobile/features/trust_score/presentation/widgets/jauge_trust_score.dart';
import 'package:kartier_mobile/features/trust_score/presentation/widgets/section_trust_score.dart';
import 'package:kartier_mobile/main.dart';

import '../../../helpers/accessibilite.dart';
import '../fakes/fake_trust_score_repository.dart';
import '../fakes/trust_scores_exemples.dart';

const _reperes =
    'Lecture du score : confiance faible en dessous de 40, moyenne de 40 à 70, élevée au-delà de 70.';

void main() {
  late FakeTrustScoreRepository depot;
  late TrustScoreCubit cubit;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() {
    depot = FakeTrustScoreRepository();
    cubit = TrustScoreCubit(depot);
  });

  tearDown(() => cubit.close());

  Future<void> monter(
    WidgetTester tester, {
    ThemeData? theme,
    double echelleTexte = 1,
    double hauteur = 1600,
  }) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = Size(360 * 3, hauteur * 3);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? buildTheme(),
        builder: (context, enfant) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(echelleTexte)),
          child: enfant!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: BlocProvider.value(value: cubit, child: const SectionTrustScore()),
          ),
        ),
      ),
    );
  }

  /// Charge [cubit] avec la réponse courante du dépôt, puis laisse la page se reconstruire.
  Future<void> charger(WidgetTester tester) async {
    await cubit.charger('p-1');
    await tester.pumpAndSettle();
  }

  PeintreJaugeTrustScore peintre(WidgetTester tester) => tester
      .widget<CustomPaint>(
        find.descendant(of: find.byType(JaugeTrustScore), matching: find.byType(CustomPaint)),
      )
      .painter! as PeintreJaugeTrustScore;

  Color fondDeLaCarte(WidgetTester tester) => tester
      .widget<Material>(
        find.descendant(of: find.byType(Card), matching: find.byType(Material)).first,
      )
      .color!;

  group('chargement', () {
    testWidgets('avant et pendant la lecture : indicateur annoncé, pas de score affiché',
        (tester) async {
      depot.lectureRetenue = Completer<void>();
      await monter(tester);
      expect(find.text('Calcul du score de confiance…'), findsOneWidget, reason: 'état initial');

      unawaited(cubit.charger('p-1'));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Calcul du score de confiance…'), findsOneWidget);
      expect(find.byType(JaugeTrustScore), findsNothing);

      depot.lectureRetenue!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(JaugeTrustScore), findsOneWidget);
    });
  });

  group('score calculé', () {
    testWidgets('jauge à 85 %, score et couverture dits, cinq critères expliqués', (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester);
      await charger(tester);

      expect(find.text('Score de confiance'), findsOneWidget);
      expect(find.text('85'), findsOneWidget);
      expect(find.text('/ 100'), findsOneWidget);
      expect(peintre(tester).progression, closeTo(0.85, 1e-9));
      expect(find.bySemanticsLabel('Score de confiance : 85 sur 100'), findsOneWidget);
      expect(
        find.text('Calculé sur 70 % des critères : les autres manquent encore de données.'),
        findsOneWidget,
      );

      const attendus = {
        'Note des clients': '81,3 / 100 · 4 avis',
        'Missions menées à terme': '80 / 100 · 5 demandes clôturées',
        'Rapidité de réponse': 'Pas encore mesuré sur Kartier',
        'Compte vérifié': 'Oui, par l’équipe Kartier',
        'Absence de litiges': 'Pas encore assez de données (2 prestations)',
      };
      for (final MapEntry(key: critere, value: detail) in attendus.entries) {
        expect(find.text(critere), findsOneWidget, reason: critere);
        expect(find.text(detail), findsOneWidget, reason: detail);
      }
      expect(find.text('poids 30 %'), findsOneWidget);
      expect(find.text('poids 15 %'), findsNWidgets(3));
      poignee.dispose();
    });

    testWidgets('repères des niveaux du badge, sous l’explication : une lecture du score',
        (tester) async {
      await monter(tester);
      await charger(tester);

      final reperes = find.text(_reperes);
      expect(reperes, findsOneWidget);
      expect(
        tester.getTopLeft(reperes).dy,
        greaterThan(tester.getBottomLeft(find.textContaining('Calculé sur 70')).dy),
      );
      expect(
        tester.getBottomLeft(reperes).dy,
        lessThan(tester.getTopLeft(find.text('Ce qui compose le score')).dy),
      );
    });

    testWidgets('barres de progression pour les seuls critères mesurés (hors vérification)',
        (tester) async {
      await monter(tester);
      await charger(tester);

      final valeurs = tester
          .widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .map((barre) => barre.value)
          .toList();
      expect(valeurs, [closeTo(0.813, 1e-9), closeTo(0.8, 1e-9)]);
    });

    testWidgets('chaque critère est lu d’un bloc par les lecteurs d’écran', (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester);
      await charger(tester);

      expect(
        tester.getSemantics(find.text('Note des clients')),
        containsSemantics(label: 'Note des clients\npoids 30 %\n81,3 / 100 · 4 avis'),
      );
      poignee.dispose();
    });
  });

  group('pas encore de score (nouveau prestataire)', () {
    testWidgets('jauge vide, tiret, explication honnête, observations visibles', (tester) async {
      final poignee = tester.ensureSemantics();
      depot.reponse = trustScoreNonCalcule();
      await monter(tester);
      await charger(tester);

      expect(find.text('—'), findsOneWidget);
      expect(find.text('/ 100'), findsNothing);
      expect(peintre(tester).progression, 0);
      expect(find.bySemanticsLabel('Score de confiance : pas encore de score'), findsOneWidget);
      expect(find.text('Pas encore de score : il faut plus d’activité sur Kartier pour le calculer.'),
          findsOneWidget);
      expect(find.text('Pas encore assez de données (1 demande clôturée)'), findsOneWidget);
      expect(find.text('Aucune donnée pour l’instant'), findsNWidgets(2));
      expect(find.text('Pas encore vérifié'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.text(_reperes), findsNothing, reason: 'aucun niveau à lire sans score');
      poignee.dispose();
    });
  });

  group('échecs', () {
    testWidgets('hors ligne : message, puis « Réessayer » relance la lecture et affiche le score',
        (tester) async {
      depot.erreur = const NetworkFailure();
      await monter(tester);
      await charger(tester);

      expect(find.text('Score de confiance indisponible hors connexion.'), findsOneWidget);
      expect(find.byType(JaugeTrustScore), findsNothing);

      depot.erreur = null;
      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();

      expect(depot.appels, ['p-1', 'p-1']);
      expect(find.text('85'), findsOneWidget);
    });

    testWidgets('erreur serveur : message générique et « Réessayer »', (tester) async {
      depot.erreur = const ServerFailure('Réponse HTTP 500');
      await monter(tester);
      await charger(tester);

      expect(find.text('Le score de confiance n’a pas pu être chargé.'), findsOneWidget);
      expect(find.text('Réessayer'), findsOneWidget);
    });

    testWidgets('compte sans score (404) : dit simplement, sans proposer de réessayer',
        (tester) async {
      depot.erreur = const NotFoundFailure('absent');
      await monter(tester);
      await charger(tester);

      expect(find.text('Ce compte n’a pas de score de confiance.'), findsOneWidget);
      expect(find.text('Réessayer'), findsNothing);
    });

    testWidgets('le message d’échec est annoncé dès son apparition (région dynamique)',
        (tester) async {
      final poignee = tester.ensureSemantics();
      depot.erreur = const NetworkFailure();
      await monter(tester);
      await charger(tester);

      expect(
        tester.getSemantics(find.text('Score de confiance indisponible hors connexion.')),
        containsSemantics(isLiveRegion: true),
      );
      poignee.dispose();
    });
  });

  group('thème et accessibilité', () {
    for (final (nom, fabriqueTheme) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
      testWidgets('thème $nom : arc de la jauge visible (≥ 3:1) et score lisible (≥ 4,5:1) sur la carte',
          (tester) async {
        final theme = fabriqueTheme();
        await monter(tester, theme: theme);
        await charger(tester);

        final fond = fondDeLaCarte(tester);
        final jauge = peintre(tester);
        expect(jauge.couleurValeur, theme.colorScheme.onPrimaryContainer, reason: 'jeton du thème');
        expect(contraste(jauge.couleurValeur, fond), greaterThanOrEqualTo(3));
        for (final texte in ['85', '/ 100', 'Note des clients', '81,3 / 100 · 4 avis', 'poids 30 %', _reperes]) {
          expect(contraste(couleurDuTexte(tester, find.text(texte)), fond), greaterThanOrEqualTo(4.5),
              reason: texte);
        }
      });

      testWidgets('thème $nom : barres des critères visibles (≥ 3:1) sur la carte', (tester) async {
        await monter(tester, theme: fabriqueTheme());
        await charger(tester);

        final fond = fondDeLaCarte(tester);
        for (final barre
            in tester.widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator))) {
          expect(contraste(barre.color!, fond), greaterThanOrEqualTo(3));
        }
      });

      testWidgets('thème $nom : message d’échec lisible (≥ 4,5:1)', (tester) async {
        depot.erreur = const NetworkFailure();
        await monter(tester, theme: fabriqueTheme());
        await charger(tester);

        final couleur =
            couleurDuTexte(tester, find.text('Score de confiance indisponible hors connexion.'));
        expect(contraste(couleur, fondDeLaCarte(tester)), greaterThanOrEqualTo(4.5));
      });
    }

    testWidgets('texte agrandi (× 2) sur petit écran : aucun débordement, score ou échec',
        (tester) async {
      await monter(tester, echelleTexte: 2, hauteur: 3000);
      await charger(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('85'), findsOneWidget);

      depot.erreur = const NetworkFailure();
      await cubit.recharger();
      await tester.pumpAndSettle();
      expect(find.text('Réessayer'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
