import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/plateforme/reglages_application.dart';
import 'package:kartier_mobile/features/auth/domain/entities/user.dart';
import 'package:kartier_mobile/features/auth/domain/usecases/login_usecase.dart';
import 'package:kartier_mobile/features/auth/domain/usecases/register_usecase.dart';
import 'package:kartier_mobile/features/auth/presentation/viewmodels/auth_cubit.dart';
import 'package:kartier_mobile/features/chat/domain/repositories/chat_repository.dart';
import 'package:kartier_mobile/features/chat/domain/repositories/message_vocal_repository.dart';
import 'package:kartier_mobile/features/chat/domain/services/enregistreur_vocal.dart';
import 'package:kartier_mobile/features/chat/domain/services/fichiers_vocaux.dart';
import 'package:kartier_mobile/features/chat/domain/services/lecteur_audio.dart';
import 'package:kartier_mobile/features/chat/domain/services/minuteur.dart';
import 'package:kartier_mobile/features/chat/presentation/views/chat_page.dart';
import 'package:kartier_mobile/features/profile/domain/repositories/profile_repository.dart';
import 'package:kartier_mobile/features/profile/presentation/views/prestataire_profile_page.dart';
import 'package:kartier_mobile/features/trust_score/domain/repositories/trust_score_repository.dart';
import 'package:kartier_mobile/injection/injection.dart';
import 'package:kartier_mobile/main.dart';
import 'package:kartier_mobile/router/app_router.dart';

import '../features/auth/fakes/fake_auth_repository.dart';
import '../features/chat/fakes/fake_ouverture_conversation.dart';
import '../features/chat/fakes/fakes_vocal.dart';
import '../features/kyc/fakes/fakes_kyc.dart' show FakeReglagesApplication;
import '../features/profile/fakes/fake_profile_repository.dart';
import '../features/trust_score/fakes/fake_trust_score_repository.dart';

// Le VRAI routeur de l'application (AppRouter, #21). L'ancien test du profil montait sa propre table
// de routes, où « /chat/new » était seule : il ne pouvait pas voir que « /chat/:conversationId »,
// déclarée avant, la masquait. Ici, la table est celle de la production ; seuls les dépôts et les
// services de l'appareil sont des substituts.

const _idPrestataire = '8c1d9e2f-0a3b-4c5d-8e6f-7a8b9c0d1e2f';

const _client = User(id: 'u-client-1', nom: 'Yao Kouassi', email: 'yao@example.com', role: UserRole.client);

/// `testWidgets` borné à 2 minutes : un blocage échoue vite au lieu d'occuper le poste 10 minutes.
void testerRouteur(String description, WidgetTesterCallback corps) =>
    testWidgets(description, corps, timeout: const Timeout(Duration(minutes: 2)));

/// Chemins des routes fixes (sans paramètre) de [routes], sous-routes comprises.
Iterable<(String, GoRoute)> routesFixes(List<RouteBase> routes, [String parent = '']) sync* {
  for (final route in routes) {
    var chemin = parent;
    if (route is GoRoute) {
      chemin = route.path.startsWith('/') ? route.path : '${parent == '/' ? '' : parent}/${route.path}';
      if (!chemin.contains(':')) yield (chemin, route);
    }
    yield* routesFixes(route.routes, chemin);
  }
}

/// Routes fixes de [routeur] que go_router n'atteint pas : il retient la PREMIÈRE route de la table
/// qui correspond à l'adresse, et une route paramétrée déclarée avant une route fixe la masque.
List<String> routesMasquees(GoRouter routeur) => [
      for (final (chemin, route) in routesFixes(routeur.configuration.routes))
        if (!identical(routeur.configuration.findMatch(chemin).last.route, route)) chemin,
    ];

void main() {
  late FakeChatRepositoryOuverture depotChat;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() {
    depotChat = FakeChatRepositoryOuverture()..reponseOuverture = conversationOuverte(prestataireId: _idPrestataire);
  });

  tearDown(() => getIt.reset());

  /// Session ouverte d'un client (le routeur renvoie sinon vers la connexion).
  Future<AuthCubit> sessionClient() async {
    final depotAuth = FakeAuthRepository(jetonStocke: 'jeton-de-test', utilisateurCourant: _client);
    final auth = AuthCubit(
      loginUseCase: LoginUseCase(depotAuth),
      registerUseCase: RegisterUseCase(depotAuth),
      authRepository: depotAuth,
    );
    addTearDown(auth.close);
    await auth.restoreSession();
    expect(auth.state, isA<AuthAuthenticated>());
    return auth;
  }

  /// Démarre l'application sur [chemin], avec le vrai routeur et ses vraies pages.
  Future<GoRouter> demarrer(WidgetTester tester, String chemin) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(360 * 3, 780 * 3);
    addTearDown(tester.view.reset);

    // Tout naît dans le corps du test (zone du temps simulé), cubits compris (créés par les routes).
    final auth = await sessionClient();
    getIt
      ..registerSingleton<ProfileRepository>(FakeProfileRepository(profil: profilDeTest(id: _idPrestataire)))
      ..registerSingleton<TrustScoreRepository>(FakeTrustScoreRepository())
      ..registerSingleton<ChatRepository>(depotChat)
      ..registerSingleton<EnregistreurVocal>(FakeEnregistreurVocal())
      ..registerSingleton<MessageVocalRepository>(FakeMessageVocalRepository())
      ..registerSingleton<Minuteur>(FakeMinuteur())
      ..registerSingleton<ReglagesApplication>(FakeReglagesApplication())
      ..registerSingleton<LecteurAudio>(FakeLecteurAudio())
      ..registerSingleton<FichiersVocaux>(FakeFichiersVocaux());

    final routeur = AppRouter(auth).router;
    addTearDown(routeur.dispose);
    routeur.go(chemin);
    await tester.pumpWidget(MaterialApp.router(theme: buildTheme(), routerConfig: routeur));
    await tester.pumpAndSettle();
    return routeur;
  }

  /// Le bouton « Contacter » (FilledButton.icon : sous-classe privée, introuvable par son type).
  Finder boutonContacter() => find.ancestor(
        of: find.text('Contacter'),
        matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
      );

  bool contacterActif(WidgetTester tester) => tester.widget<ButtonStyleButton>(boutonContacter()).enabled;

  /// Pages de conversation de la pile, cachées comprises : deux pages empilées se verraient ici.
  Finder pagesConversation() => find.byType(ChatPage, skipOffstage: false);

  group('table des routes', () {
    testWidgets('aucune route fixe n’est masquée par une route paramétrée déclarée avant elle', (tester) async {
      final routeur = AppRouter(await sessionClient()).router;
      addTearDown(routeur.dispose);

      // Le contrôle porte bien sur toute la table de la production.
      expect(
        routesFixes(routeur.configuration.routes).map((route) => route.$1),
        containsAll(['/auth/login', '/home', '/profile/edit', '/notifications', '/demandes/creer']),
      );
      expect(routesMasquees(routeur), isEmpty);
    });

    testWidgets('le contrôle repère un masquage (table de démonstration, l’ancien défaut de « /chat/new »)',
        (tester) async {
      Widget vide(BuildContext _, GoRouterState __) => const SizedBox.shrink();
      final demonstration = GoRouter(routes: [
        GoRoute(path: '/chat/:conversationId', builder: vide),
        GoRoute(path: '/chat/new', builder: vide),
        GoRoute(path: '/profile/edit', builder: vide),
        GoRoute(path: '/profile/:userId', builder: vide),
      ]);
      addTearDown(demonstration.dispose);

      expect(routesMasquees(demonstration), ['/chat/new']);
    });
  });

  group('adresse d’une conversation : seul un identifiant du serveur ouvre ChatPage', () {
    for (final litteral in ['new', 'nouvelle', 'p-1']) {
      testerRouteur('« /chat/$litteral » : jamais ChatPage, conversation introuvable', (tester) async {
        await demarrer(tester, '/chat/$litteral');

        expect(pagesConversation(), findsNothing);
        expect(find.text('Cette conversation est introuvable.'), findsOneWidget);
        expect(depotChat.lecturesHistorique, isEmpty, reason: 'aucune lecture de conversation');
      });
    }

    testerRouteur('« /chat/<UUID>?nom=… » : la conversation désignée, avec le nom de l’interlocuteur', (tester) async {
      await demarrer(tester, '/chat/$idConversationOuverte?nom=${Uri.encodeComponent('Awa Koné')}');

      final page = tester.widget<ChatPage>(pagesConversation());
      expect(page.conversationId, idConversationOuverte);
      expect(page.interlocuteurNom, 'Awa Koné');
      expect(page.currentUserId, 'u-client-1');
      expect(depotChat.lecturesHistorique, [idConversationOuverte]);
    });
  });

  group('« Contacter » sur le profil d’un prestataire', () {
    testerRouteur('le serveur ouvre ou retrouve la conversation : sa page s’affiche, avec SON identifiant',
        (tester) async {
      await demarrer(tester, '/profile/$_idPrestataire');
      expect(find.byType(PrestataireProfilePage), findsOneWidget);

      await tester.tap(find.text('Contacter'));
      await tester.pumpAndSettle();

      expect(depotChat.ouvertures, [(prestataireId: _idPrestataire, demandeId: null)]);
      expect(pagesConversation(), findsOneWidget);
      final page = tester.widget<ChatPage>(pagesConversation());
      expect(page.conversationId, idConversationOuverte);
      expect(page.interlocuteurNom, 'Awa Koné');
      expect(page.currentUserId, 'u-client-1');
      // La conversation chargée et suivie en temps réel est celle du serveur.
      expect(depotChat.lecturesHistorique, [idConversationOuverte]);
      expect(depotChat.abonnementsTempsReel, [idConversationOuverte]);
    });

    testerRouteur('nom de l’interlocuteur transmis intact, même avec « & », « / », « ? » et accents', (tester) async {
      const nom = 'Kouamé & Fils / Électricité ? 100 %';
      depotChat.reponseOuverture = conversationOuverte(prestataireId: _idPrestataire, prestataireNom: nom);
      await demarrer(tester, '/profile/$_idPrestataire');

      await tester.tap(find.text('Contacter'));
      await tester.pumpAndSettle();

      final page = tester.widget<ChatPage>(pagesConversation());
      expect(page.interlocuteurNom, nom);
      expect(page.conversationId, idConversationOuverte);
    });

    testerRouteur('retour au profil puis nouvel appui : la même conversation, redemandée au serveur', (tester) async {
      await demarrer(tester, '/profile/$_idPrestataire');
      await tester.tap(find.text('Contacter'));
      await tester.pumpAndSettle();

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(pagesConversation(), findsNothing);
      expect(find.byType(PrestataireProfilePage), findsOneWidget);
      expect(contacterActif(tester), isTrue);

      await tester.tap(find.text('Contacter'));
      await tester.pumpAndSettle();

      expect(depotChat.ouvertures, hasLength(2));
      expect(pagesConversation(), findsOneWidget);
      expect(tester.widget<ChatPage>(pagesConversation()).conversationId, idConversationOuverte);
    });

    testerRouteur('pendant la demande : « Contacter » inactif, progression dans le bouton, puis la conversation',
        (tester) async {
      depotChat.ouvertureRetenue = Completer<void>();
      await demarrer(tester, '/profile/$_idPrestataire');

      await tester.tap(find.text('Contacter'));
      await tester.pump();

      expect(contacterActif(tester), isFalse);
      expect(find.descendant(of: boutonContacter(), matching: find.byType(CircularProgressIndicator)), findsOneWidget);
      expect(pagesConversation(), findsNothing);

      depotChat.ouvertureRetenue!.complete();
      await tester.pumpAndSettle();

      expect(pagesConversation(), findsOneWidget);
    });

    testerRouteur('double appui pendant la demande : une seule demande, une seule page de conversation',
        (tester) async {
      depotChat.ouvertureRetenue = Completer<void>();
      await demarrer(tester, '/profile/$_idPrestataire');

      // Aucune image entre les deux appuis : le bouton est encore actif à l'écran.
      await tester.tap(find.text('Contacter'));
      await tester.tap(find.text('Contacter'));
      depotChat.ouvertureRetenue!.complete();
      await tester.pumpAndSettle();

      expect(depotChat.ouvertures, hasLength(1));
      expect(pagesConversation(), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(PrestataireProfilePage), findsOneWidget);
    });

    testerRouteur('double appui, réponse immédiate du serveur : une seule page de conversation', (tester) async {
      await demarrer(tester, '/profile/$_idPrestataire');

      await tester.tap(find.text('Contacter'));
      await tester.tap(find.text('Contacter'));
      await tester.pumpAndSettle();

      expect(depotChat.ouvertures, hasLength(1));
      expect(pagesConversation(), findsOneWidget);
    });

    for (final (nom, echec, message) in <(String, Failure, String)>[
      ('refus (403)', const ForbiddenFailure(), 'Accès refusé. Reconnectez-vous, puis réessayez.'),
      ('refus motivé du serveur', const ValidationFailure('Un prestataire ne peut pas se contacter lui-même.'),
          'Un prestataire ne peut pas se contacter lui-même.'),
      ('prestataire introuvable (404)', const NotFoundFailure('Ressource introuvable'), 'Ce prestataire est introuvable.'),
      ('erreur du serveur', const ServerFailure('Réponse HTTP 500'),
          'Impossible d’ouvrir la conversation pour le moment. Réessayez.'),
    ]) {
      testerRouteur('$nom : annoncé sur le profil, aucune conversation, « Contacter » de nouveau disponible',
          (tester) async {
        depotChat.erreurOuverture = echec;
        await demarrer(tester, '/profile/$_idPrestataire');

        await tester.tap(find.text('Contacter'));
        await tester.pumpAndSettle();

        expect(find.text(message), findsOneWidget);
        expect(pagesConversation(), findsNothing);
        expect(find.byType(PrestataireProfilePage), findsOneWidget);
        expect(contacterActif(tester), isTrue);
      });
    }

    testerRouteur('profil quitté pendant la demande : ni conversation, ni annonce, aucune erreur', (tester) async {
      depotChat
        ..ouvertureRetenue = Completer<void>()
        ..erreurOuverture = const NetworkFailure();
      final routeur = await demarrer(tester, '/chat/new');
      unawaited(routeur.push('/profile/$_idPrestataire'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Contacter'));
      await tester.pump();
      await tester.pageBack();
      await tester.pumpAndSettle();
      depotChat.ouvertureRetenue!.complete();
      await tester.pumpAndSettle();

      expect(find.byType(PrestataireProfilePage, skipOffstage: false), findsNothing);
      expect(pagesConversation(), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testerRouteur('hors ligne : annoncé ; une fois le réseau revenu, un nouvel appui ouvre la conversation',
        (tester) async {
      depotChat.erreurOuverture = const NetworkFailure();
      await demarrer(tester, '/profile/$_idPrestataire');

      await tester.tap(find.text('Contacter'));
      await tester.pumpAndSettle();

      expect(find.text('Pas de connexion internet. Vérifiez votre connexion, puis réessayez.'), findsOneWidget);
      expect(pagesConversation(), findsNothing);
      expect(contacterActif(tester), isTrue);

      depotChat.erreurOuverture = null;
      await tester.tap(find.text('Contacter'));
      await tester.pumpAndSettle();

      expect(depotChat.ouvertures, hasLength(2));
      expect(tester.widget<ChatPage>(pagesConversation()).conversationId, idConversationOuverte);
    });
  });
}
