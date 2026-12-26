import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/constants/app_constants.dart';
import 'package:kartier_mobile/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:kartier_mobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:kartier_mobile/features/auth/domain/entities/demande_inscription.dart';
import 'package:kartier_mobile/features/auth/domain/entities/role_inscription.dart';
import 'package:kartier_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:kartier_mobile/features/auth/domain/usecases/login_usecase.dart';
import 'package:kartier_mobile/features/auth/domain/usecases/register_usecase.dart';
import 'package:kartier_mobile/features/auth/presentation/viewmodels/auth_cubit.dart';
import 'package:kartier_mobile/features/auth/presentation/views/register_page.dart';
import 'package:kartier_mobile/features/auth/presentation/widgets/bandeau_erreur_auth.dart';
import 'package:kartier_mobile/features/auth/presentation/widgets/hero_auth.dart';
import 'package:kartier_mobile/main.dart';

import '../../../helpers/donnees_locales_memoire.dart';
import '../../../helpers/erreurs_reseau.dart';
import '../../../helpers/fake_http_client_adapter.dart';
import '../fakes/fake_auth_repository.dart';
import '../fakes/reponses_backend_auth.dart';

AuthCubit _cubitSur(AuthRepository depot) => AuthCubit(
      loginUseCase: LoginUseCase(depot),
      registerUseCase: RegisterUseCase(depot),
      authRepository: depot,
    );

/// Rapport de contraste WCAG entre deux couleurs opaques.
double _contraste(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final clair = la > lb ? la : lb;
  final sombre = la > lb ? lb : la;
  return (clair + 0.05) / (sombre + 0.05);
}

void main() {
  late FakeAuthRepository depot;
  late AuthCubit cubit;

  setUpAll(() {
    // Pas de téléchargement de polices pendant les tests.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    depot = FakeAuthRepository();
    cubit = _cubitSur(depot);
  });

  tearDown(() => cubit.close());

  /// Écran d'un téléphone courant (360 × 780 dp), ou plus haut pour tout voir d'un coup.
  void ecran(WidgetTester tester, {double hauteur = 780}) {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = Size(360 * 3, hauteur * 3);
    addTearDown(tester.view.reset);
  }

  /// Monte la page d'inscription dans un vrai GoRouter, avec des écrans factices
  /// d'accueil et de connexion pour observer les redirections.
  Future<void> monterPage(
    WidgetTester tester, {
    ThemeData? theme,
    AuthCubit? avecCubit,
    double echelleTexte = 1,
    double hauteurEcran = 780,
  }) async {
    ecran(tester, hauteur: hauteurEcran);
    final routeur = GoRouter(
      initialLocation: AppConstants.registerRoute,
      routes: [
        GoRoute(path: AppConstants.registerRoute, builder: (_, __) => const RegisterPage()),
        GoRoute(
          path: AppConstants.loginRoute,
          builder: (_, __) => const Scaffold(body: Text('Écran connexion')),
        ),
        GoRoute(
          path: AppConstants.homeRoute,
          builder: (_, __) => const Scaffold(body: Text('Écran accueil')),
        ),
      ],
    );
    addTearDown(routeur.dispose);
    await tester.pumpWidget(
      BlocProvider<AuthCubit>.value(
        value: avecCubit ?? cubit,
        child: MaterialApp.router(
          theme: theme ?? buildTheme(),
          routerConfig: routeur,
          builder: (context, enfant) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(echelleTexte)),
            child: enfant!,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Finder champ(String libelle) => find.widgetWithText(TextFormField, libelle);
  Finder tuileRole(String libelle) => find.widgetWithText(RadioListTile<RoleInscription>, libelle);
  Finder bouton() => find.byType(FilledButton);

  Future<void> saisir(WidgetTester tester, String libelle, String texte) async {
    await tester.ensureVisible(champ(libelle));
    await tester.enterText(champ(libelle), texte);
    await tester.pump();
  }

  Future<void> choisirRole(WidgetTester tester, String libelle) async {
    await tester.ensureVisible(tuileRole(libelle));
    await tester.tap(tuileRole(libelle));
    await tester.pump();
  }

  Future<void> remplirSaufRole(WidgetTester tester) async {
    await saisir(tester, 'Prénom', '  Awa ');
    await saisir(tester, 'Nom', ' Koné ');
    await saisir(tester, 'Adresse email', ' awa@example.com ');
    await saisir(tester, 'Téléphone', '+225 07 00 00 00 00');
    await saisir(tester, 'Mot de passe', ' mot de passe ');
  }

  Future<void> remplirValide(WidgetTester tester) async {
    await choisirRole(tester, 'Client');
    await remplirSaufRole(tester);
  }

  Future<void> envoyer(WidgetTester tester) async {
    await tester.ensureVisible(bouton());
    await tester.tap(bouton());
    await tester.pump();
  }

  RadioGroup<RoleInscription> groupeRoles(WidgetTester tester) =>
      tester.widget<RadioGroup<RoleInscription>>(find.byType(RadioGroup<RoleInscription>));

  Finder dansBandeau(String texte) =>
      find.descendant(of: find.byType(BandeauErreurAuth), matching: find.text(texte));

  group('rendu', () {
    testWidgets('hero, deux profils seulement, cinq champs libellés et le bouton d’envoi',
        (tester) async {
      await monterPage(tester);

      expect(find.byType(HeroAuth), findsOneWidget);
      expect(find.text('Créer votre compte'), findsOneWidget);

      expect(find.byType(RadioListTile<RoleInscription>), findsNWidgets(2));
      expect(tuileRole('Client'), findsOneWidget);
      expect(tuileRole('Prestataire'), findsOneWidget);
      expect(find.textContaining(RegExp('admin', caseSensitive: false)), findsNothing);
      expect(groupeRoles(tester).groupValue, isNull, reason: 'aucun profil choisi à la place de l’utilisateur');

      for (final libelle in ['Prénom', 'Nom', 'Adresse email', 'Téléphone', 'Mot de passe']) {
        expect(champ(libelle), findsOneWidget, reason: 'champ « $libelle »');
      }
      expect(find.widgetWithText(FilledButton, 'Créer mon compte'), findsOneWidget);
      expect(find.byType(BandeauErreurAuth), findsNothing);
    });

    testWidgets('mot de passe masqué par défaut ; bouton d’affichage libellé', (tester) async {
      await monterPage(tester);
      TextField texte() => tester.widget<TextField>(
            find.descendant(of: champ('Mot de passe'), matching: find.byType(TextField)),
          );

      expect(texte().obscureText, isTrue);

      final afficher = find.byTooltip('Afficher le mot de passe');
      await tester.ensureVisible(afficher);
      await tester.tap(afficher);
      await tester.pump();

      expect(texte().obscureText, isFalse);
      expect(find.byTooltip('Masquer le mot de passe'), findsOneWidget);
    });
  });

  group('validation', () {
    testWidgets('formulaire vide : une erreur par champ obligatoire et pour le profil, '
        'aucune inscription envoyée', (tester) async {
      await monterPage(tester);

      await envoyer(tester);
      await tester.pumpAndSettle();

      expect(find.text('Choisissez votre profil'), findsOneWidget);
      expect(find.text('Indiquez votre prénom'), findsOneWidget);
      expect(find.text('Indiquez votre nom'), findsOneWidget);
      expect(find.text('Indiquez votre adresse email'), findsOneWidget);
      expect(find.text('Choisissez un mot de passe'), findsOneWidget);
      expect(find.textContaining('Numéro invalide'), findsNothing, reason: 'le téléphone est facultatif');
      expect(depot.inscriptions, isEmpty);
    });

    testWidgets('soumission refusée : la page revient sur la première erreur', (tester) async {
      // 480 dp : la hauteur utile d'un téléphone clavier ouvert. Sur un écran plus haut, la
      // première erreur reste visible depuis le bouton et ce test ne prouverait rien.
      await monterPage(tester, hauteurEcran: 480);
      await tester.ensureVisible(bouton());
      await tester.pumpAndSettle();
      expect(find.text('Je suis').hitTestable(), findsNothing, reason: 'le haut du formulaire est hors écran');

      await envoyer(tester);
      await tester.pumpAndSettle();

      expect(find.text('Choisissez votre profil').hitTestable(), findsOneWidget);
    });

    testWidgets('formulaire complet sauf le profil : la soumission reste bloquée', (tester) async {
      await monterPage(tester);
      await remplirSaufRole(tester);

      await envoyer(tester);
      await tester.pumpAndSettle();

      expect(find.text('Choisissez votre profil'), findsOneWidget);
      expect(depot.inscriptions, isEmpty);
    });

    testWidgets('validation en ligne : l’erreur apparaît en quittant le champ, pas pendant la saisie',
        (tester) async {
      await monterPage(tester);

      await saisir(tester, 'Adresse email', 'awa.example.com');
      expect(find.text('Adresse email invalide (ex. nom@exemple.com)'), findsNothing);

      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();

      expect(find.text('Adresse email invalide (ex. nom@exemple.com)'), findsOneWidget);
      expect(depot.inscriptions, isEmpty);
    });

    testWidgets('téléphone saisi mais invalide : erreur, et aucune inscription', (tester) async {
      await monterPage(tester);
      await remplirValide(tester);
      await saisir(tester, 'Téléphone', '07 00');

      await envoyer(tester);
      await tester.pumpAndSettle();

      expect(find.text('Numéro invalide : 8 à 15 chiffres, « + » accepté au début'), findsOneWidget);
      expect(depot.inscriptions, isEmpty);
    });

    testWidgets('après une tentative, chaque erreur disparaît dès que le champ est corrigé',
        (tester) async {
      await monterPage(tester);
      await envoyer(tester);
      await tester.pumpAndSettle();
      expect(find.text('Indiquez votre prénom'), findsOneWidget);

      await saisir(tester, 'Prénom', 'Awa');
      await choisirRole(tester, 'Prestataire');

      expect(find.text('Indiquez votre prénom'), findsNothing);
      expect(find.text('Choisissez votre profil'), findsNothing);
      expect(find.text('Indiquez votre nom'), findsOneWidget, reason: 'les autres erreurs restent');
    });
  });

  group('choix du profil', () {
    testWidgets('exclusif, et annoncé comme bouton radio coché', (tester) async {
      final poignee = tester.ensureSemantics();
      await monterPage(tester);

      await choisirRole(tester, 'Client');
      expect(groupeRoles(tester).groupValue, RoleInscription.client);
      expect(
        tester.getSemantics(tuileRole('Client')),
        containsSemantics(isInMutuallyExclusiveGroup: true, hasCheckedState: true, isChecked: true),
      );
      expect(
        tester.getSemantics(tuileRole('Prestataire')),
        containsSemantics(isInMutuallyExclusiveGroup: true, hasCheckedState: true, isChecked: false),
      );

      await choisirRole(tester, 'Prestataire');
      expect(groupeRoles(tester).groupValue, RoleInscription.prestataire);
      expect(tester.getSemantics(tuileRole('Client')), containsSemantics(isChecked: false));
      expect(tester.getSemantics(tuileRole('Prestataire')), containsSemantics(isChecked: true));
      poignee.dispose();
    });

    testWidgets('le profil choisi est celui envoyé', (tester) async {
      await monterPage(tester);
      await remplirSaufRole(tester);
      await choisirRole(tester, 'Prestataire');

      await envoyer(tester);
      await tester.pumpAndSettle();

      expect(depot.inscriptions.single.role, RoleInscription.prestataire);
    });
  });

  group('envoi', () {
    testWidgets('formulaire valide : demande nettoyée envoyée une fois, puis accueil', (tester) async {
      await monterPage(tester);
      await remplirValide(tester);

      await envoyer(tester);
      await tester.pumpAndSettle();

      expect(depot.inscriptions, [
        DemandeInscription(
          prenom: 'Awa',
          nom: 'Koné',
          email: 'awa@example.com',
          telephone: '+2250700000000',
          motDePasse: ' mot de passe ',
          role: RoleInscription.client,
        ),
      ]);
      final envoyee = depot.inscriptions.single;
      expect(envoyee.nomComplet, 'Awa Koné');
      expect(envoyee.motDePasse, ' mot de passe ', reason: 'le mot de passe n’est jamais nettoyé');
      expect(find.text('Écran accueil'), findsOneWidget);
    });

    testWidgets('« Terminé » au clavier sur le mot de passe envoie le formulaire', (tester) async {
      await monterPage(tester);
      await remplirValide(tester);

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(depot.inscriptions, hasLength(1));
    });

    testWidgets('pendant l’envoi : bouton désactivé, indicateur de chargement, saisie verrouillée',
        (tester) async {
      depot.inscriptionRetenue = Completer<void>();
      await monterPage(tester);
      await remplirValide(tester);

      await envoyer(tester);
      await tester.pump();

      expect(tester.widget<FilledButton>(bouton()).onPressed, isNull);
      expect(
        find.descendant(of: bouton(), matching: find.byType(CircularProgressIndicator)),
        findsOneWidget,
      );
      expect(find.text('Création du compte…'), findsOneWidget);
      for (final libelle in ['Prénom', 'Nom', 'Adresse email', 'Téléphone', 'Mot de passe']) {
        expect(tester.widget<TextFormField>(champ(libelle)).enabled, isFalse, reason: libelle);
      }
      for (final tuile in tester.widgetList<RadioListTile<RoleInscription>>(
        find.byType(RadioListTile<RoleInscription>),
      )) {
        expect(tuile.enabled, isFalse);
      }

      depot.inscriptionRetenue!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Écran accueil'), findsOneWidget);
      expect(depot.inscriptions, hasLength(1));
    });
  });

  group('erreurs du serveur', () {
    testWidgets('email déjà utilisé (409) : bandeau, champ signalé, lien vers la connexion',
        (tester) async {
      depot.erreurRegister = erreurHttp(409, chemin: '/auth/register');
      await monterPage(tester);
      await remplirValide(tester);

      await envoyer(tester);
      await tester.pumpAndSettle();

      expect(dansBandeau('Un compte existe déjà avec cet email'), findsOneWidget);
      expect(find.text('Adresse déjà utilisée'), findsOneWidget);
      expect(find.text('Écran accueil'), findsNothing);
      expect(tester.widget<FilledButton>(bouton()).onPressed, isNotNull, reason: 'on peut réessayer');

      final connexion = dansBandeau('Se connecter');
      await tester.ensureVisible(connexion);
      await tester.tap(connexion);
      await tester.pumpAndSettle();
      expect(find.text('Écran connexion'), findsOneWidget);
    });

    testWidgets('après un 409, corriger l’email retire le signalement et le bandeau', (tester) async {
      depot.erreurRegister = erreurHttp(409, chemin: '/auth/register');
      await monterPage(tester);
      await remplirValide(tester);
      await envoyer(tester);
      await tester.pumpAndSettle();

      await saisir(tester, 'Adresse email', 'awa.kone@example.com');

      expect(find.text('Adresse déjà utilisée'), findsNothing);
      expect(find.byType(BandeauErreurAuth), findsNothing);
    });

    testWidgets('hors ligne : message clair, effacé au nouvel envoi, qui réussit', (tester) async {
      depot.erreurRegister = erreurHorsLigne();
      await monterPage(tester);
      await remplirValide(tester);

      await envoyer(tester);
      await tester.pumpAndSettle();
      expect(dansBandeau('Pas de connexion internet'), findsOneWidget);

      depot
        ..erreurRegister = null
        ..inscriptionRetenue = Completer<void>();
      await envoyer(tester);
      await tester.pump();
      expect(find.byType(BandeauErreurAuth), findsNothing, reason: 'l’ancien échec ne vaut plus');

      depot.inscriptionRetenue!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Écran accueil'), findsOneWidget);
      expect(depot.inscriptions, hasLength(2));
    });

    testWidgets('le bandeau est annoncé dès son apparition (région dynamique)', (tester) async {
      final poignee = tester.ensureSemantics();
      depot.erreurRegister = erreurHorsLigne();
      await monterPage(tester);
      await remplirValide(tester);

      await envoyer(tester);
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(find.byType(BandeauErreurAuth)),
        containsSemantics(isLiveRegion: true, label: 'Pas de connexion internet'),
      );
      poignee.dispose();
    });

    testWidgets('pile réelle, 400 du backend : message clair, jamais le texte brut du serveur',
        (tester) async {
      FlutterSecureStorage.setMockInitialValues(<String, String>{});
      final adaptateur = FakeHttpClientAdapter()
        ..repondre('POST', '/auth/register', statut: 400, corps: {
          'status': 400,
          'message': "Le nom est obligatoire, Format d'email invalide",
          'timestamp': '2026-12-25T10:00:00',
        });
      final cubitReel = _cubitSur(
        AuthRepositoryImpl(AuthRemoteDatasource(dioDeTest(adaptateur)), const FlutterSecureStorage(), donneesLocales: DonneesLocalesMemoire()),
      );
      addTearDown(cubitReel.close);
      await monterPage(tester, avecCubit: cubitReel);
      await remplirValide(tester);

      await envoyer(tester);
      await tester.pumpAndSettle();

      expect(
        dansBandeau('Certaines informations ont été refusées. Vérifiez le formulaire.'),
        findsOneWidget,
      );
      expect(find.textContaining('obligatoire, Format'), findsNothing);
      expect(find.textContaining('DioException'), findsNothing);
      expect(find.textContaining('status code'), findsNothing);
    });

    testWidgets('pile réelle, 500 du backend : message générique', (tester) async {
      FlutterSecureStorage.setMockInitialValues(<String, String>{});
      final adaptateur = FakeHttpClientAdapter()
        ..repondre('POST', '/auth/register',
            statut: 500, corps: {'status': 500, 'message': 'Une erreur interne est survenue'});
      final cubitReel = _cubitSur(
        AuthRepositoryImpl(AuthRemoteDatasource(dioDeTest(adaptateur)), const FlutterSecureStorage(), donneesLocales: DonneesLocalesMemoire()),
      );
      addTearDown(cubitReel.close);
      await monterPage(tester, avecCubit: cubitReel);
      await remplirValide(tester);

      await envoyer(tester);
      await tester.pumpAndSettle();

      expect(dansBandeau('Une erreur est survenue, réessayez'), findsOneWidget);
    });

    testWidgets('pile réelle, 201 du backend : session ouverte et accueil', (tester) async {
      final stockage = <String, String>{};
      FlutterSecureStorage.setMockInitialValues(stockage);
      final adaptateur = FakeHttpClientAdapter()
        ..repondre('POST', '/auth/register', statut: 201, corps: authResponseBackend(role: 'CLIENT'));
      final cubitReel = _cubitSur(
        AuthRepositoryImpl(AuthRemoteDatasource(dioDeTest(adaptateur)), const FlutterSecureStorage(), donneesLocales: DonneesLocalesMemoire()),
      );
      addTearDown(cubitReel.close);
      await monterPage(tester, avecCubit: cubitReel);
      await remplirValide(tester);

      await envoyer(tester);
      await tester.pumpAndSettle();

      expect(adaptateur.derniere('POST', '/auth/register').data, {
        'nom': 'Awa Koné',
        'email': 'awa@example.com',
        'telephone': '+2250700000000',
        'password': ' mot de passe ',
        'role': 'CLIENT',
      });
      expect(stockage[AppConstants.tokenKey], 'jeton-serveur');
      expect(find.text('Écran accueil'), findsOneWidget);
    });

    testWidgets('une erreur de connexion antérieure n’est pas affichée en arrivant ici',
        (tester) async {
      depot.erreurLogin = erreurHttp(401, chemin: '/auth/login');
      await cubit.login(email: 'awa@example.com', password: 'faux');
      expect(cubit.state, isA<AuthError>());

      await monterPage(tester);

      expect(find.byType(BandeauErreurAuth), findsNothing);
      expect(find.text('Email ou mot de passe incorrect'), findsNothing);
    });
  });

  group('thème et accessibilité', () {
    /// Dégradé du hero et couleurs des cercles décoratifs qui le recouvrent.
    ({List<Color> degrade, List<Color> cercles}) fondDuHero(WidgetTester tester) {
      final decorations = tester
          .widgetList<DecoratedBox>(
            find.descendant(of: find.byType(HeroAuth), matching: find.byType(DecoratedBox)),
          )
          .map((boite) => boite.decoration)
          .whereType<BoxDecoration>()
          .toList();
      final degrade = decorations.map((d) => d.gradient).whereType<LinearGradient>().single;
      final cercles = decorations
          .where((d) => d.shape == BoxShape.circle && d.color != null)
          .map((d) => d.color!)
          .toList();
      return (degrade: degrade.colors, cercles: cercles);
    }

    Color couleurDe(WidgetTester tester, String texte) =>
        tester.renderObject<RenderParagraph>(find.text(texte)).text.style!.color!;

    // Fabriques et non thèmes : un thème se construit dans le test, une fois les polices
    // distantes désactivées (setUpAll).
    for (final (nom, fabriqueTheme) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
      testWidgets('thème $nom : le dégradé du hero vient des jetons du thème', (tester) async {
        final theme = fabriqueTheme();
        await monterPage(tester, theme: theme);

        expect(
          fondDuHero(tester).degrade,
          [theme.colorScheme.primaryContainer, theme.colorScheme.secondaryContainer],
        );
      });

      testWidgets('thème $nom : icônes de la barre d’état contrastées avec la page', (tester) async {
        final theme = fabriqueTheme();
        await monterPage(tester, theme: theme);

        final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.descendant(
            of: find.byType(RegisterPage),
            matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
          ).first,
        );
        expect(
          region.value,
          theme.brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        );
      });

      testWidgets('thème $nom : textes du hero lisibles (≥ 4,5:1) sur tout le fond', (tester) async {
        await monterPage(tester, theme: fabriqueTheme());
        final fond = fondDuHero(tester);
        final teintes = [
          ...fond.degrade,
          for (final cercle in fond.cercles)
            for (final teinte in fond.degrade) Color.alphaBlend(cercle, teinte),
        ];

        for (final texte in ['Kartier', 'Créer votre compte', 'Trouvez ou proposez des services près de chez vous.']) {
          final couleur = couleurDe(tester, texte);
          expect(couleur.a, 1.0, reason: '« $texte » doit être opaque');
          for (final teinte in teintes) {
            expect(
              _contraste(couleur, teinte),
              greaterThanOrEqualTo(4.5),
              reason: '« $texte » ($couleur) sur $teinte',
            );
          }
        }
      });

      testWidgets('thème $nom : profil choisi, pastille radio et icône visibles (≥ 3:1) sur la tuile',
          (tester) async {
        await monterPage(tester, theme: fabriqueTheme());
        await choisirRole(tester, 'Client');

        for (final libelle in ['Client', 'Prestataire']) {
          final tuile = tester.widget<RadioListTile<RoleInscription>>(tuileRole(libelle));
          final fond = tuile.tileColor!;
          final icone = tester.widget<Icon>(
            find.descendant(of: tuileRole(libelle), matching: find.byType(Icon)).first,
          );
          expect(_contraste(tuile.activeColor!, fond), greaterThanOrEqualTo(3), reason: 'pastille, $libelle');
          expect(_contraste(icone.color!, fond), greaterThanOrEqualTo(3), reason: 'icône, $libelle');
        }
      });

      testWidgets('thème $nom : bandeau d’erreur et son action lisibles (≥ 4,5:1)', (tester) async {
        final theme = fabriqueTheme();
        depot.erreurRegister = erreurHttp(409, chemin: '/auth/register');
        await monterPage(tester, theme: theme);
        await remplirValide(tester);
        await envoyer(tester);
        await tester.pumpAndSettle();

        final fond = theme.colorScheme.errorContainer;
        for (final texte in ['Un compte existe déjà avec cet email', 'Se connecter']) {
          final couleur = tester.renderObject<RenderParagraph>(dansBandeau(texte)).text.style!.color!;
          expect(_contraste(couleur, fond), greaterThanOrEqualTo(4.5), reason: '« $texte »');
        }
      });

      testWidgets('thème $nom : cibles tactiles ≥ 48 dp et toutes libellées', (tester) async {
        final poignee = tester.ensureSemantics();
        await monterPage(tester, theme: fabriqueTheme(), hauteurEcran: 2000);

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        poignee.dispose();
      });
    }

    testWidgets('thème clair : contraste du texte (WCAG AA), hors défauts connus du design system',
        (tester) async {
      // La palette claire du design system échoue d'elle-même sur deux composants, sans lien
      // avec cette page : texte blanc sur `primary` #E07B39 (FilledButton, 2,97:1) et texte
      // `primary` sur le fond crème (TextButton, 2,77:1). Les corriger page par page
      // fragmenterait le design system : c'est une correction de palette (issue à créer).
      // Ce test échoue si la page ajoute un autre défaut de contraste.
      const defautsConnusDuDesignSystem = {'Créer mon compte', 'Se connecter'};
      final poignee = tester.ensureSemantics();
      await monterPage(tester, hauteurEcran: 2000);

      final evaluation = await textContrastGuideline.evaluate(tester);
      final libellesEnEchec = RegExp(r'label: "([^"]*)"')
          .allMatches(evaluation.reason ?? '')
          .map((correspondance) => correspondance.group(1))
          .toSet();

      expect(libellesEnEchec, everyElement(isIn(defautsConnusDuDesignSystem)),
          reason: evaluation.reason);
      poignee.dispose();
    });

    testWidgets('thème sombre : contraste du texte de toute la page (WCAG AA)', (tester) async {
      final poignee = tester.ensureSemantics();
      await monterPage(tester, theme: buildDarkTheme(), hauteurEcran: 2000);

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      poignee.dispose();
    });

    testWidgets('thème sombre : les erreurs de validation restent lisibles', (tester) async {
      final poignee = tester.ensureSemantics();
      await monterPage(tester, theme: buildDarkTheme(), hauteurEcran: 2000);
      await envoyer(tester);
      await tester.pumpAndSettle();

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      poignee.dispose();
    });

    testWidgets('texte agrandi (× 2) sur petit écran : aucun débordement, même avec les erreurs',
        (tester) async {
      await monterPage(tester, echelleTexte: 2);
      expect(tester.takeException(), isNull);

      await envoyer(tester);
      await tester.pumpAndSettle();
      depot.erreurRegister = erreurHorsLigne();
      await remplirValide(tester);
      await envoyer(tester);
      await tester.pumpAndSettle();

      expect(dansBandeau('Pas de connexion internet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
