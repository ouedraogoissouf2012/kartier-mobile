import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/constants/app_constants.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/notifications/presentation/viewmodels/compteur_notifications_cubit.dart';
import 'package:kartier_mobile/features/notifications/presentation/viewmodels/notifications_cubit.dart';
import 'package:kartier_mobile/features/notifications/presentation/views/notifications_page.dart';
import 'package:kartier_mobile/features/notifications/presentation/widgets/bouton_notifications.dart';
import 'package:kartier_mobile/main.dart';

import '../fakes/fake_notification_repository.dart';
import '../fakes/notifications_exemples.dart';

// Entrée de la page des notifications depuis l'accueil : bouton à cloche et pastille du nombre
// de non lues (GET /notifications/count), relu au retour de la page.

void main() {
  late FakeNotificationRepository depot;
  late CompteurNotificationsCubit compteur;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() {
    depot = FakeNotificationRepository();
    compteur = CompteurNotificationsCubit(depot);
  });

  tearDown(() => compteur.close());

  /// Accueil factice portant le bouton ; la route des notifications est câblée comme dans
  /// `AppRouter` (un cubit neuf par ouverture).
  Future<void> monter(WidgetTester tester, {ThemeData? theme}) async {
    await compteur.actualiser();
    final routeur = GoRouter(
      initialLocation: '/accueil',
      routes: [
        GoRoute(
          path: '/accueil',
          builder: (_, __) => BlocProvider<CompteurNotificationsCubit>.value(
            value: compteur,
            child: Scaffold(
              appBar: AppBar(title: const Text('Accueil'), actions: const [BoutonNotifications()]),
            ),
          ),
        ),
        GoRoute(
          path: AppConstants.notificationsRoute,
          builder: (_, __) => BlocProvider(
            create: (_) => NotificationsCubit(depot),
            child: NotificationsPage(horloge: () => maintenantDeTest),
          ),
        ),
      ],
    );
    addTearDown(routeur.dispose);
    await tester.pumpWidget(MaterialApp.router(theme: theme ?? buildTheme(), routerConfig: routeur));
    await tester.pumpAndSettle();
  }

  Finder pastille() => find.byType(Badge);

  bool pastilleVisible(WidgetTester tester) => tester.widget<Badge>(pastille()).isLabelVisible;

  group('pastille', () {
    testWidgets('aucune non lue : pas de pastille, libellé « Notifications »', (tester) async {
      depot.notifications = [for (final n in boiteDeReception()) n.marqueeLue()];
      await monter(tester);

      expect(pastilleVisible(tester), isFalse);
      expect(find.byTooltip('Notifications'), findsOneWidget);
    });

    testWidgets('deux non lues : pastille « 2 », libellé « Notifications, 2 non lues »', (tester) async {
      await monter(tester);

      expect(pastilleVisible(tester), isTrue);
      expect(find.descendant(of: pastille(), matching: find.text('2')), findsOneWidget);
      expect(find.byTooltip('Notifications, 2 non lues'), findsOneWidget);
    });

    testWidgets('une seule non lue : libellé au singulier', (tester) async {
      depot.notifications = [notificationDeTest(recueA: DateTime(2026, 12, 26, 9))];
      await monter(tester);

      expect(find.byTooltip('Notifications, 1 non lue'), findsOneWidget);
    });

    testWidgets('au-delà de 99 : « 99+ » ; le libellé dit le nombre exact', (tester) async {
      depot.notifications = [
        for (var i = 0; i < 120; i++) notificationDeTest(id: 'n$i', recueA: DateTime(2026, 12, 26, 9)),
      ];
      await monter(tester);

      expect(find.descendant(of: pastille(), matching: find.text('99+')), findsOneWidget);
      expect(find.byTooltip('Notifications, 120 non lues'), findsOneWidget);
    });

    testWidgets('pastille aux couleurs du thème (design system), sans doublon pour les lecteurs d’écran',
        (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester);

      final badge = tester.widget<Badge>(pastille());
      expect(badge.backgroundColor, isNull, reason: 'couleur du thème (colorScheme.error)');
      expect(badge.textColor, isNull, reason: 'couleur du thème (colorScheme.onError)');
      // Un seul nœud : le bouton, dont l'infobulle dit le nombre ; le chiffre de la pastille n'est
      // pas lu une seconde fois.
      final noeud = tester.getSemantics(find.byType(IconButton));
      expect(noeud, containsSemantics(tooltip: 'Notifications, 2 non lues', isButton: true, hasTapAction: true));
      expect(noeud.label, isEmpty);
      expect(find.bySemanticsLabel(RegExp('2')), findsNothing);
      poignee.dispose();
    });

    for (final (nom, fabriqueTheme) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
      testWidgets('thème $nom : cible tactile ≥ 48 dp, libellée', (tester) async {
        final poignee = tester.ensureSemantics();
        await monter(tester, theme: fabriqueTheme());

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        poignee.dispose();
      });
    }
  });

  group('ouverture de la page', () {
    testWidgets('ouvre la page des notifications', (tester) async {
      await monter(tester);

      await tester.tap(find.byType(BoutonNotifications));
      await tester.pumpAndSettle();

      expect(find.byType(NotificationsPage), findsOneWidget);
      expect(find.text('Devis accepté'), findsOneWidget);
    });

    testWidgets('« Tout marquer comme lu » puis retour : le compteur est relu, la pastille disparaît',
        (tester) async {
      await monter(tester);
      expect(depot.nbComptages, 1);

      await tester.tap(find.byType(BoutonNotifications));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tout marquer comme lu'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(depot.nbComptages, 2);
      expect(pastilleVisible(tester), isFalse);
      expect(find.byTooltip('Notifications'), findsOneWidget);
    });

    testWidgets('retour sans rien marquer : le compteur est relu quand même (nouvelles notifications)',
        (tester) async {
      await monter(tester);
      await tester.tap(find.byType(BoutonNotifications));
      await tester.pumpAndSettle();
      depot.notifications = [
        notificationDeTest(id: 'n-0', recueA: DateTime(2026, 12, 26, 9, 59)),
        ...depot.notifications,
      ];

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Notifications, 3 non lues'), findsOneWidget);
    });

    testWidgets('relecture en échec au retour : la dernière valeur connue reste affichée', (tester) async {
      await monter(tester);
      await tester.tap(find.byType(BoutonNotifications));
      await tester.pumpAndSettle();
      depot.erreurCompteur = const NetworkFailure();

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(depot.nbComptages, 2);
      expect(find.byTooltip('Notifications, 2 non lues'), findsOneWidget);
    });
  });
}
