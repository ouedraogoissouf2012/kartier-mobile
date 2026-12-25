import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/constants/app_constants.dart';
import 'package:kartier_mobile/features/auth/domain/usecases/login_usecase.dart';
import 'package:kartier_mobile/features/auth/domain/usecases/register_usecase.dart';
import 'package:kartier_mobile/features/auth/presentation/viewmodels/auth_cubit.dart';
import 'package:kartier_mobile/features/auth/presentation/views/login_page.dart';

import '../../../helpers/erreurs_reseau.dart';
import '../fakes/fake_auth_repository.dart';

void main() {
  late FakeAuthRepository depot;
  late AuthCubit cubit;

  setUpAll(() {
    // Pas de téléchargement de polices pendant les tests.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    depot = FakeAuthRepository();
    cubit = AuthCubit(
      loginUseCase: LoginUseCase(depot),
      registerUseCase: RegisterUseCase(depot),
      authRepository: depot,
    );
  });

  tearDown(() => cubit.close());

  /// Monte la page de connexion dans un vrai GoRouter, avec un écran d'accueil
  /// factice pour observer la redirection.
  Future<void> monterPage(WidgetTester tester) async {
    final routeur = GoRouter(
      initialLocation: AppConstants.loginRoute,
      routes: [
        GoRoute(path: AppConstants.loginRoute, builder: (_, __) => const LoginPage()),
        GoRoute(
          path: AppConstants.homeRoute,
          builder: (_, __) => const Scaffold(body: Text('Écran accueil')),
        ),
      ],
    );
    addTearDown(routeur.dispose);
    await tester.pumpWidget(
      BlocProvider<AuthCubit>.value(
        value: cubit,
        child: MaterialApp.router(routerConfig: routeur),
      ),
    );
    await tester.pump();
  }

  Finder champ(String libelle) => find.widgetWithText(TextFormField, libelle);

  Future<void> saisir(WidgetTester tester, {required String email, required String motDePasse}) async {
    await tester.enterText(champ('Adresse email'), email);
    await tester.enterText(champ('Mot de passe'), motDePasse);
  }

  Future<void> valider(WidgetTester tester) async {
    final bouton = find.widgetWithText(ElevatedButton, 'Se connecter');
    await tester.ensureVisible(bouton);
    await tester.tap(bouton);
    await tester.pump();
  }

  testWidgets('champs vides : erreurs de validation et aucune tentative de connexion', (tester) async {
    await monterPage(tester);

    await valider(tester);

    expect(find.text('Email requis'), findsOneWidget);
    expect(find.text('Mot de passe requis'), findsOneWidget);
    expect(depot.connexions, isEmpty);
  });

  testWidgets('email sans @ : « Email invalide » et aucune tentative de connexion', (tester) async {
    await monterPage(tester);
    await saisir(tester, email: 'awa.example.com', motDePasse: 'mot-de-passe-test');

    await valider(tester);

    expect(find.text('Email invalide'), findsOneWidget);
    expect(depot.connexions, isEmpty);
  });

  testWidgets('formulaire valide : connexion avec l’email nettoyé et le mot de passe intact, '
      'puis redirection vers l’accueil', (tester) async {
    await monterPage(tester);
    await saisir(tester, email: '  awa@example.com ', motDePasse: ' mot de passe ');

    await valider(tester);
    await tester.pumpAndSettle();

    expect(depot.connexions, [(email: 'awa@example.com', password: ' mot de passe ')]);
    expect(find.text('Écran accueil'), findsOneWidget);
  });

  testWidgets('pendant la connexion : bouton désactivé et indicateur de chargement', (tester) async {
    depot.connexionRetenue = Completer<void>();
    await monterPage(tester);
    await saisir(tester, email: 'awa@example.com', motDePasse: 'mot-de-passe-test');

    await valider(tester);
    await tester.pump();

    final bouton = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(bouton.onPressed, isNull);
    expect(
      find.descendant(of: find.byType(ElevatedButton), matching: find.byType(CircularProgressIndicator)),
      findsOneWidget,
    );

    depot.connexionRetenue!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('identifiants refusés : le message d’erreur s’affiche et l’on reste sur la page',
      (tester) async {
    depot.erreurLogin = erreurHttp(401, chemin: '/auth/login');
    await monterPage(tester);
    await saisir(tester, email: 'awa@example.com', motDePasse: 'faux');

    await valider(tester);
    await tester.pump();

    expect(find.text('Email ou mot de passe incorrect'), findsOneWidget);
    expect(find.text('Écran accueil'), findsNothing);
    final bouton = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(bouton.onPressed, isNotNull, reason: 'l’utilisateur doit pouvoir réessayer');
  });
}
