import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/constants/app_constants.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/notifications/data/datasources/notification_remote_datasource.dart';
import 'package:kartier_mobile/features/notifications/data/repositories/notification_repository_impl.dart';
import 'package:kartier_mobile/features/notifications/presentation/viewmodels/notifications_cubit.dart';
import 'package:kartier_mobile/features/notifications/presentation/views/notifications_page.dart';
import 'package:kartier_mobile/features/notifications/presentation/widgets/tuile_notification.dart';
import 'package:kartier_mobile/main.dart';

import '../../../helpers/accessibilite.dart';
import '../../../helpers/fake_http_client_adapter.dart';
import '../fakes/fake_notification_repository.dart';
import '../fakes/notifications_exemples.dart';
import '../fakes/reponses_backend_notifications.dart';

// Monte la VRAIE NotificationsPage (#39), avec un cubit sur un dépôt en mémoire, ou sur la pile
// réelle (Dio, datasource, repository) dont seul le réseau est simulé.

const _rubriques = ['Aujourd’hui', 'Hier', 'Cette semaine', 'Décembre', 'Novembre', 'Décembre 2025'];

const _confirmationMarquage = 'Toutes les notifications sont marquées comme lues.';
const _marquageHorsLigne = 'Pas de connexion internet : vos notifications n’ont pas été marquées comme lues.';
const _marquageEchoue = 'Vos notifications n’ont pas pu être marquées comme lues. Réessayez dans un instant.';
const _actualisationHorsLigne = 'Pas de connexion internet : la liste n’a pas pu être actualisée.';
const _actualisationEchouee = 'La liste n’a pas pu être actualisée. Réessayez dans un instant.';

void main() {
  late FakeNotificationRepository depot;
  late NotificationsCubit cubit;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() {
    depot = FakeNotificationRepository();
    cubit = NotificationsCubit(depot);
  });

  tearDown(() => cubit.close());

  /// Ouvre la page par `push` depuis un accueil factice (elle a donc un retour).
  Future<void> monter(
    WidgetTester tester, {
    ThemeData? theme,
    double echelleTexte = 1,
    double largeur = 360,
    double hauteur = 780,
    NotificationsCubit? avecCubit,
    bool lectureRetenue = false,
    DateTime? maintenant,
  }) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = Size(largeur * 3, hauteur * 3);
    addTearDown(tester.view.reset);

    final routeur = GoRouter(
      initialLocation: '/accueil',
      routes: [
        GoRoute(path: '/accueil', builder: (_, __) => const Scaffold(body: Text('Écran accueil'))),
        GoRoute(
          path: AppConstants.notificationsRoute,
          builder: (_, __) => BlocProvider<NotificationsCubit>.value(
            value: avecCubit ?? cubit,
            child: NotificationsPage(horloge: () => maintenant ?? maintenantDeTest),
          ),
        ),
      ],
    );
    addTearDown(routeur.dispose);

    await tester.pumpWidget(MaterialApp.router(
      theme: theme ?? buildTheme(),
      routerConfig: routeur,
      builder: (context, enfant) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(echelleTexte)),
        child: enfant!,
      ),
    ));
    unawaited(routeur.push(AppConstants.notificationsRoute));
    if (lectureRetenue) {
      // Un indicateur de progression tourne sans fin : laisser passer la transition seulement.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    } else {
      await tester.pumpAndSettle();
    }
  }

  Finder tuile(String titre) => find.ancestor(of: find.text(titre), matching: find.byType(TuileNotification));

  Finder dansTuile(String titre, Finder cible) => find.descendant(of: tuile(titre), matching: cible);

  /// Bouton de type [T] portant [texte] : `find.byType` ne trouve pas les variantes `.icon`.
  Finder bouton<T extends Widget>(String texte) => find.ancestor(
        of: find.text(texte),
        matching: find.byWidgetPredicate((widget) => widget is T),
      );

  Finder toutMarquer() => bouton<TextButton>('Tout marquer comme lu');

  /// Libellé sémantique d'une notification : tout ce qu'elle dit, d'un bloc.
  String annonce(String titre, String message, String horodatage, {required bool nonLue}) =>
      [if (nonLue) 'Non lue', titre, message, horodatage].join('\n');

  /// Le seuil du RefreshIndicator est proportionnel à la hauteur de la vue : tirer d'autant.
  Future<void> tirerPourActualiser(WidgetTester tester) async {
    final vue = find.byType(Scrollable).first;
    await tester.fling(vue, Offset(0, tester.getSize(vue).height * 0.45), 1000);
    await tester.pumpAndSettle();
  }

  double haut(WidgetTester tester, Finder cible) => tester.getTopLeft(cible).dy;

  group('chargement', () {
    testWidgets('pendant la lecture : indicateur annoncé, ni liste ni compteur', (tester) async {
      final poignee = tester.ensureSemantics();
      depot.lectureRetenue = Completer<void>();
      await monter(tester, lectureRetenue: true);

      expect(find.bySemanticsLabel('Chargement des notifications'), findsOneWidget);
      expect(find.byType(TuileNotification), findsNothing);
      expect(find.text('2 non lues'), findsNothing);

      depot.lectureRetenue!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Devis accepté'), findsOneWidget);
      poignee.dispose();
    });

    testWidgets('à l’ouverture : une seule lecture de la boîte, aucun comptage séparé', (tester) async {
      await monter(tester);

      expect(depot.nbLectures, 1);
      expect(depot.nbComptages, 0);
      expect(find.text('Notifications'), findsOneWidget);
    });
  });

  group('liste groupée par jour', () {
    testWidgets('rubriques dans l’ordre : Aujourd’hui, Hier, Cette semaine, puis les mois', (tester) async {
      await monter(tester, hauteur: 3000);

      for (final rubrique in _rubriques) {
        expect(find.text(rubrique), findsOneWidget, reason: rubrique);
      }
      for (var i = 1; i < _rubriques.length; i++) {
        expect(haut(tester, find.text(_rubriques[i])), greaterThan(haut(tester, find.text(_rubriques[i - 1]))),
            reason: '${_rubriques[i]} sous ${_rubriques[i - 1]}');
      }
    });

    testWidgets('chaque notification sous sa rubrique, avec son heure ou sa date', (tester) async {
      await monter(tester, hauteur: 3000);

      final attendus = [
        ('Aujourd’hui', 'Devis accepté', '09:30'),
        ('Aujourd’hui', 'Paiement reçu', '08:05'),
        ('Hier', 'Nouveau devis', '18:45'),
        ('Cette semaine', 'Identité vérifiée', 'Mercredi, 14:05'),
        ('Décembre', 'Litige ouvert', '1er décembre, 09:00'),
        ('Novembre', 'Évaluations révélées', '30 novembre, 16:20'),
        ('Décembre 2025', 'Demande annulée', '31 décembre, 23:59'),
      ];
      for (final (rubrique, titre, horodatage) in attendus) {
        expect(dansTuile(titre, find.text(horodatage)), findsOneWidget, reason: titre);
        final index = _rubriques.indexOf(rubrique);
        expect(haut(tester, tuile(titre)), greaterThan(haut(tester, find.text(rubrique))), reason: titre);
        if (index + 1 < _rubriques.length) {
          expect(haut(tester, tuile(titre)), lessThan(haut(tester, find.text(_rubriques[index + 1]))),
              reason: titre);
        }
      }
      expect(
        find.text('Votre paiement de 15 000 FCFA pour « Réparation de fuites » est en sécurité chez Kartier.'),
        findsOneWidget,
      );
    });

    testWidgets('rubriques datées par l’horloge reçue, pas par la date du jour', (tester) async {
      // Lundi 6 janvier 2031 : loin de toute date réelle d'exécution, toutes les notifications
      // de la boîte tombent dans des mois passés.
      await monter(tester, hauteur: 3000, maintenant: DateTime(2031, 1, 6, 10));

      expect(find.text('Décembre 2026'), findsOneWidget);
      expect(find.text('Novembre 2026'), findsOneWidget);
      expect(find.text('Aujourd’hui'), findsNothing);
      expect(dansTuile('Devis accepté', find.text('26 décembre, 09:30')), findsOneWidget);
    });

    testWidgets('rubriques annoncées comme titres aux lecteurs d’écran', (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester, hauteur: 3000);

      for (final rubrique in _rubriques) {
        expect(tester.getSemantics(find.text(rubrique)), containsSemantics(label: rubrique, isHeader: true));
      }
      poignee.dispose();
    });

    testWidgets('non lue : annoncée « Non lue », titre en gras, pastille et icône actives ; lue : rien de tout cela',
        (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester);

      expect(
        find.bySemanticsLabel(annonce('Devis accepté',
            'Le client a accepté votre devis pour « Réparation de fuites ».', '09:30', nonLue: true)),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(annonce(
            'Paiement reçu',
            'Votre paiement de 15 000 FCFA pour « Réparation de fuites » est en sécurité chez Kartier.',
            '08:05',
            nonLue: false)),
        findsOneWidget,
      );

      expect(tester.widget<Text>(find.text('Devis accepté')).style!.fontWeight, FontWeight.w700);
      expect(tester.widget<Text>(find.text('Paiement reçu')).style!.fontWeight, FontWeight.w500);
      expect(dansTuile('Devis accepté', find.byType(IndicateurNonLue)), findsOneWidget);
      expect(dansTuile('Paiement reçu', find.byType(IndicateurNonLue)), findsNothing);
      expect(dansTuile('Devis accepté', find.byIcon(Icons.notifications_active_rounded)), findsOneWidget);
      expect(dansTuile('Paiement reçu', find.byIcon(Icons.notifications_none_rounded)), findsOneWidget);
      poignee.dispose();
    });

    testWidgets('titre (150 car.) et message (500 car.) affichés en entier : rien n’est tronqué', (tester) async {
      final titre = '${'T' * 149}.';
      final message = 'Message ${'m' * 491}.';
      depot.notifications = [notificationDeTest(titre: titre, message: message, recueA: DateTime(2026, 12, 26, 9))];
      await monter(tester, hauteur: 3000);

      for (final texte in [titre, message]) {
        expect(tester.widget<Text>(find.text(texte)).maxLines, isNull);
        expect(tester.renderObject<RenderParagraph>(find.text(texte)).didExceedMaxLines, isFalse);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('une notification n’est pas un bouton : aucun marquage individuel (backend #76)', (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester);

      expect(tester.getSemantics(tuile('Devis accepté')), isNot(containsSemantics(hasTapAction: true)));
      await tester.tap(find.text('Devis accepté'));
      await tester.pumpAndSettle();
      expect(depot.nbMarquages, 0);
      expect(find.text('2 non lues'), findsOneWidget);
      poignee.dispose();
    });
  });

  group('compteur et « Tout marquer comme lu »', () {
    testWidgets('deux non lues : compteur et action affichés en tête de liste', (tester) async {
      await monter(tester);

      expect(find.text('2 non lues'), findsOneWidget);
      expect(toutMarquer(), findsOneWidget);
      expect(haut(tester, find.text('2 non lues')), lessThan(haut(tester, find.text('Aujourd’hui'))));
    });

    testWidgets('une seule non lue : « 1 non lue »', (tester) async {
      depot.notifications = [
        notificationDeTest(id: 'a', recueA: DateTime(2026, 12, 26, 9)),
        notificationDeTest(id: 'b', titre: 'Paiement reçu', lue: true, recueA: DateTime(2026, 12, 26, 8)),
      ];
      await monter(tester);

      expect(find.text('1 non lue'), findsOneWidget);
    });

    testWidgets('tout est lu : ni compteur ni action', (tester) async {
      depot.notifications = [for (final n in boiteDeReception()) n.marqueeLue()];
      await monter(tester);

      expect(find.textContaining('non lue'), findsNothing);
      expect(find.text('Tout marquer comme lu'), findsNothing);
    });

    testWidgets('tout marquer comme lu : une requête ; compteur, action et pastilles disparaissent ; '
        'confirmation affichée', (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester);

      await tester.tap(toutMarquer());
      await tester.pumpAndSettle();

      expect(depot.nbMarquages, 1);
      expect(find.textContaining('non lue'), findsNothing);
      expect(find.text('Tout marquer comme lu'), findsNothing);
      expect(find.byType(IndicateurNonLue), findsNothing);
      expect(find.bySemanticsLabel(RegExp('^Non lue')), findsNothing);
      expect(tester.widget<Text>(find.text('Devis accepté')).style!.fontWeight, FontWeight.w500);
      expect(find.text(_confirmationMarquage), findsOneWidget);
      poignee.dispose();
    });

    testWidgets('pendant le marquage : action désactivée, un second appui n’envoie rien', (tester) async {
      depot.marquageRetenu = Completer<void>();
      await monter(tester);

      await tester.tap(toutMarquer());
      await tester.pump();
      expect(tester.widget<ButtonStyleButton>(toutMarquer()).onPressed, isNull);
      await tester.tap(toutMarquer(), warnIfMissed: false);
      await tester.pump();

      depot.marquageRetenu!.complete();
      await tester.pumpAndSettle();
      expect(depot.nbMarquages, 1);
      expect(find.textContaining('non lue'), findsNothing);
    });

    testWidgets('échec hors ligne : message, rien n’est marqué, l’action reste disponible', (tester) async {
      depot.erreurMarquage = const NetworkFailure();
      await monter(tester, hauteur: 3000);

      await tester.tap(toutMarquer());
      await tester.pumpAndSettle();

      expect(find.text(_marquageHorsLigne), findsOneWidget);
      expect(find.text(_confirmationMarquage), findsNothing);
      expect(find.text('2 non lues'), findsOneWidget);
      expect(find.byType(IndicateurNonLue), findsNWidgets(2));
      expect(tester.widget<ButtonStyleButton>(toutMarquer()).onPressed, isNotNull);
    });

    testWidgets('échec serveur : message générique, jamais le texte technique', (tester) async {
      depot.erreurMarquage = const ServerFailure('Réponse HTTP 500');
      await monter(tester);

      await tester.tap(toutMarquer());
      await tester.pumpAndSettle();

      expect(find.text(_marquageEchoue), findsOneWidget);
      expect(find.textContaining('HTTP'), findsNothing);
      expect(find.text('2 non lues'), findsOneWidget);
    });
  });

  group('tirer pour actualiser', () {
    testWidgets('relit la boîte et affiche les nouvelles notifications', (tester) async {
      await monter(tester);
      depot.notifications = [
        notificationDeTest(id: 'n-0', titre: 'Devis refusé', recueA: DateTime(2026, 12, 26, 9, 55)),
        ...depot.notifications,
      ];

      await tirerPourActualiser(tester);

      expect(depot.nbLectures, 2);
      expect(find.text('Devis refusé'), findsOneWidget);
      expect(find.text('3 non lues'), findsOneWidget);
    });

    testWidgets('hors ligne : la liste reste affichée, message hors ligne', (tester) async {
      await monter(tester);
      depot.erreurLecture = const NetworkFailure();

      await tirerPourActualiser(tester);

      expect(find.text(_actualisationHorsLigne), findsOneWidget);
      expect(find.text('Devis accepté'), findsOneWidget);
      expect(find.text('2 non lues'), findsOneWidget);
    });

    testWidgets('erreur serveur : message générique', (tester) async {
      await monter(tester);
      depot.erreurLecture = const ServerFailure('Réponse HTTP 500');

      await tirerPourActualiser(tester);

      expect(find.text(_actualisationEchouee), findsOneWidget);
      expect(find.textContaining('HTTP'), findsNothing);
    });

    testWidgets('boîte vide : tirer relit aussi', (tester) async {
      depot.notifications = [];
      await monter(tester);
      depot.notifications = boiteDeReception();

      await tirerPourActualiser(tester);

      expect(depot.nbLectures, 2);
      expect(find.text('Devis accepté'), findsOneWidget);
      expect(find.text('Aucune notification'), findsNothing);
    });
  });

  group('boîte vide', () {
    testWidgets('message explicite, ni compteur ni action', (tester) async {
      depot.notifications = [];
      await monter(tester);

      expect(find.text('Aucune notification'), findsOneWidget);
      expect(
        find.text('Vous serez prévenu ici de l’avancement de vos demandes, de vos devis et de vos paiements.'),
        findsOneWidget,
      );
      expect(find.textContaining('non lue'), findsNothing);
      expect(find.text('Tout marquer comme lu'), findsNothing);
    });
  });

  group('échec du chargement', () {
    testWidgets('hors ligne : message clair ; « Réessayer » relit et affiche la liste', (tester) async {
      depot.erreurLecture = const NetworkFailure();
      await monter(tester);

      expect(find.text('Pas de connexion internet'), findsOneWidget);
      expect(find.text('Vérifiez votre connexion, puis réessayez.'), findsOneWidget);
      expect(find.byType(TuileNotification), findsNothing);

      depot.erreurLecture = null;
      await tester.tap(bouton<FilledButton>('Réessayer'));
      await tester.pumpAndSettle();

      expect(depot.nbLectures, 2);
      expect(find.text('Devis accepté'), findsOneWidget);
    });

    testWidgets('erreur serveur : message générique et « Réessayer », jamais le texte technique', (tester) async {
      depot.erreurLecture = const ServerFailure('Réponse HTTP 500');
      await monter(tester);

      expect(find.text('Notifications indisponibles'), findsOneWidget);
      expect(find.text('Vos notifications n’ont pas pu être chargées. Réessayez dans un instant.'), findsOneWidget);
      expect(find.text('Réessayer'), findsOneWidget);
      expect(find.textContaining('HTTP'), findsNothing);
    });

    testWidgets('introuvable (404) : dit, sans proposer de réessayer', (tester) async {
      depot.erreurLecture = const NotFoundFailure('absent');
      await monter(tester);

      expect(find.text('Notifications indisponibles'), findsOneWidget);
      expect(find.text('Ce service ne répond pas pour le moment.'), findsOneWidget);
      expect(find.text('Réessayer'), findsNothing);
    });

    testWidgets('l’échec est annoncé dès son apparition (région dynamique)', (tester) async {
      final poignee = tester.ensureSemantics();
      depot.erreurLecture = const NetworkFailure();
      await monter(tester);

      expect(tester.getSemantics(find.text('Pas de connexion internet')), containsSemantics(isLiveRegion: true));
      poignee.dispose();
    });

    testWidgets('en échec, le retour reste possible', (tester) async {
      depot.erreurLecture = const NetworkFailure();
      await monter(tester);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.text('Écran accueil'), findsOneWidget);
    });
  });

  group('pile réelle (Dio, datasource, repository ; seul le réseau est simulé)', () {
    late FakeHttpClientAdapter adaptateur;
    late NotificationsCubit reel;

    setUp(() {
      adaptateur = FakeHttpClientAdapter();
      reel = NotificationsCubit(NotificationRepositoryImpl(NotificationRemoteDatasource(dioDeTest(adaptateur))));
    });

    tearDown(() => reel.close());

    /// Réponse du backend : dates écrites en UTC sans fuseau, pour des heures murales de l'appareil.
    void boiteDuBackend() => adaptateur.repondre('GET', '/notifications', corps: [
          notificationBackend(
            id: idNotification1,
            titre: 'Devis accepté',
            createdAt: dateBackend(DateTime(2026, 12, 26, 9, 30, 0, 123, 456)),
          ),
          notificationBackend(
            id: idNotification2,
            titre: 'Paiement reçu',
            lue: true,
            createdAt: dateBackend(DateTime(2026, 12, 25, 23, 59, 59)),
          ),
          notificationBackend(
            id: idNotification3,
            titre: 'Litige ouvert',
            lue: true,
            createdAt: dateBackend(DateTime(2026, 12, 21)),
          ),
        ]);

    testWidgets('corps du backend : rubriques et heures de l’appareil, compteur', (tester) async {
      boiteDuBackend();
      await monter(tester, avecCubit: reel, hauteur: 3000);

      expect(dansTuile('Devis accepté', find.text('09:30')), findsOneWidget);
      expect(dansTuile('Paiement reçu', find.text('23:59')), findsOneWidget);
      expect(dansTuile('Litige ouvert', find.text('Lundi, 00:00')), findsOneWidget);
      for (final rubrique in ['Aujourd’hui', 'Hier', 'Cette semaine']) {
        expect(find.text(rubrique), findsOneWidget, reason: rubrique);
      }
      expect(find.text('1 non lue'), findsOneWidget);
    });

    testWidgets('tout marquer comme lu : PUT /notifications/lire-toutes (204 sans corps), page à jour',
        (tester) async {
      boiteDuBackend();
      adaptateur.repondreSansCorps('PUT', '/notifications/lire-toutes');
      await monter(tester, avecCubit: reel);

      await tester.tap(toutMarquer());
      await tester.pumpAndSettle();

      expect(adaptateur.derniere('PUT', '/notifications/lire-toutes').data, isNull);
      expect(find.textContaining('non lue'), findsNothing);
      expect(find.text(_confirmationMarquage), findsOneWidget);
    });

    testWidgets('500 au marquage : message générique, rien n’est marqué, jamais le texte du serveur',
        (tester) async {
      boiteDuBackend();
      adaptateur.repondre('PUT', '/notifications/lire-toutes', statut: 500, corps: erreurInterneBackend);
      await monter(tester, avecCubit: reel);

      await tester.tap(toutMarquer());
      await tester.pumpAndSettle();

      expect(find.text(_marquageEchoue), findsOneWidget);
      expect(find.text('1 non lue'), findsOneWidget);
      expect(find.textContaining('Une erreur interne'), findsNothing);
    });

    testWidgets('hors ligne, puis « Réessayer » une fois le réseau revenu', (tester) async {
      adaptateur.couperReseau('GET', '/notifications');
      await monter(tester, avecCubit: reel);
      expect(find.text('Pas de connexion internet'), findsOneWidget);

      boiteDuBackend();
      await tester.tap(bouton<FilledButton>('Réessayer'));
      await tester.pumpAndSettle();

      expect(find.text('Devis accepté'), findsOneWidget);
    });

    testWidgets('corps illisible : message générique, aucune notification inventée', (tester) async {
      adaptateur.repondre('GET', '/notifications', corps: [
        {'id': idNotification1, 'titre': 'Devis accepté', 'message': 'm', 'createdAt': '2026-12-26T09:30:00'},
      ]);
      await monter(tester, avecCubit: reel);

      expect(find.text('Notifications indisponibles'), findsOneWidget);
      expect(find.text('Devis accepté'), findsNothing);
    });
  });

  group('thème et accessibilité', () {
    for (final (nom, fabriqueTheme) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
      testWidgets('thème $nom : cartes et pastilles issues des jetons', (tester) async {
        final theme = fabriqueTheme();
        await monter(tester, theme: theme);
        final couleurs = theme.colorScheme;

        expect(tester.widget<Card>(dansTuile('Devis accepté', find.byType(Card))).color,
            couleurs.surfaceContainerHighest);
        expect(tester.widget<Card>(dansTuile('Paiement reçu', find.byType(Card))).color, isNull,
            reason: 'carte lue : couleur du thème des cartes');
      });

      testWidgets('thème $nom : textes des notifications lisibles (≥ 4,5:1) sur leur carte ; '
          'pastille, icône et point ≥ 3:1', (tester) async {
        final theme = fabriqueTheme();
        await monter(tester, theme: theme);
        final couleurs = theme.colorScheme;

        final cas = [
          ('Devis accepté', 'Le client a accepté votre devis pour « Réparation de fuites ».', '09:30',
              couleurs.surfaceContainerHighest),
          ('Paiement reçu',
              'Votre paiement de 15 000 FCFA pour « Réparation de fuites » est en sécurité chez Kartier.',
              '08:05', theme.cardTheme.color!),
        ];
        for (final (titre, message, horodatage, fond) in cas) {
          for (final texte in [titre, message, horodatage]) {
            expect(contraste(couleurDuTexte(tester, find.text(texte)), fond), greaterThanOrEqualTo(4.5),
                reason: '« $texte » ($nom)');
          }
          final pastille = dansTuile(titre, find.byType(PastilleNotification));
          final fondPastille = (tester
                  .widget<DecoratedBox>(find.descendant(of: pastille, matching: find.byType(DecoratedBox)))
                  .decoration as BoxDecoration)
              .color!;
          final icone = tester.widget<Icon>(find.descendant(of: pastille, matching: find.byType(Icon)));
          expect(contraste(icone.color!, fondPastille), greaterThanOrEqualTo(3), reason: 'icône de « $titre »');
        }

        final point = tester.widget<DecoratedBox>(
          find.descendant(of: dansTuile('Devis accepté', find.byType(IndicateurNonLue)), matching: find.byType(DecoratedBox)),
        );
        expect(contraste((point.decoration as BoxDecoration).color!, couleurs.surfaceContainerHighest),
            greaterThanOrEqualTo(3), reason: 'point « non lue »');
      });

      testWidgets('thème $nom : cibles tactiles ≥ 48 dp et toutes libellées (liste, vide, échec)', (tester) async {
        final poignee = tester.ensureSemantics();
        await monter(tester, theme: fabriqueTheme(), hauteur: 3000);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

        depot.notifications = [];
        await tirerPourActualiser(tester);
        expect(find.text('Aucune notification'), findsOneWidget);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

        final enEchec = NotificationsCubit(depot..erreurLecture = const NetworkFailure());
        addTearDown(enEchec.close);
        await monter(tester, theme: fabriqueTheme(), avecCubit: enEchec);
        expect(find.text('Réessayer'), findsOneWidget);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        poignee.dispose();
      });
    }

    testWidgets('thème clair : contraste du texte (WCAG AA), hors défauts connus du design system',
        (tester) async {
      // Défauts de la palette claire suivis par #43 : titre blanc de l'AppBar sur `primary` #E07B39
      // (2,97:1), texte `primary` du bouton texte (≈ 2,8:1) et texte blanc du bouton plein. Ce test
      // échoue si la page ajoute un autre défaut.
      const defautsConnusDuDesignSystem = {'Notifications', 'Tout marquer comme lu', 'Réessayer'};
      final poignee = tester.ensureSemantics();
      await monter(tester, hauteur: 3000);
      expect(await libellesEnEchecDeContraste(tester), everyElement(isIn(defautsConnusDuDesignSystem)));

      depot.notifications = [];
      await tirerPourActualiser(tester);
      expect(find.text('Aucune notification'), findsOneWidget);
      expect(await libellesEnEchecDeContraste(tester), everyElement(isIn(defautsConnusDuDesignSystem)));

      final enEchec = NotificationsCubit(depot..erreurLecture = const NetworkFailure());
      addTearDown(enEchec.close);
      await monter(tester, avecCubit: enEchec);
      expect(await libellesEnEchecDeContraste(tester), everyElement(isIn(defautsConnusDuDesignSystem)));
      poignee.dispose();
    });

    testWidgets('thème sombre : contraste du texte (WCAG AA) de toute la page : liste, vide, échec',
        (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester, theme: buildDarkTheme(), hauteur: 3000);
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      depot.notifications = [];
      await tirerPourActualiser(tester);
      expect(find.text('Aucune notification'), findsOneWidget);
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      final enEchec = NotificationsCubit(depot..erreurLecture = const NetworkFailure());
      addTearDown(enEchec.close);
      await monter(tester, theme: buildDarkTheme(), avecCubit: enEchec);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      poignee.dispose();
    });

    testWidgets('texte agrandi (× 2) sur petit écran : liste sans débordement, action atteignable, '
        'dernière notification lisible', (tester) async {
      await monter(tester, echelleTexte: 2, largeur: 320, hauteur: 640);
      expect(tester.takeException(), isNull);
      expect(find.text('Tout marquer comme lu').hitTestable(), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Demande annulée'), 300, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(find.text('31 décembre, 23:59').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('texte agrandi (× 2) sur petit écran : vide et échec sans débordement', (tester) async {
      depot.notifications = [];
      await monter(tester, echelleTexte: 2, largeur: 320, hauteur: 640);
      expect(find.text('Aucune notification'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final enEchec = NotificationsCubit(depot..erreurLecture = const ServerFailure('Réponse HTTP 500'));
      addTearDown(enEchec.close);
      await monter(tester, echelleTexte: 2, largeur: 320, hauteur: 640, avecCubit: enEchec);
      expect(find.text('Notifications indisponibles'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
