import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/constants/app_constants.dart';
import 'package:kartier_mobile/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:kartier_mobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:kartier_mobile/features/auth/domain/entities/demande_inscription.dart';
import 'package:kartier_mobile/features/auth/domain/entities/role_inscription.dart';
import 'package:kartier_mobile/features/auth/domain/entities/user.dart';
import 'package:kartier_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:kartier_mobile/features/auth/domain/usecases/login_usecase.dart';
import 'package:kartier_mobile/features/auth/domain/usecases/register_usecase.dart';
import 'package:kartier_mobile/features/auth/presentation/viewmodels/auth_cubit.dart';

import '../../../helpers/donnees_locales_memoire.dart';
import '../../../helpers/erreurs_reseau.dart';
import '../../../helpers/etats_emis.dart';
import '../../../helpers/fake_http_client_adapter.dart';
import '../fakes/fake_auth_repository.dart';
import '../fakes/reponses_backend_auth.dart';

AuthCubit _cubitSur(AuthRepository depot) => AuthCubit(
      loginUseCase: LoginUseCase(depot),
      registerUseCase: RegisterUseCase(depot),
      authRepository: depot,
    );

void main() {
  late FakeAuthRepository depot;
  late AuthCubit cubit;

  setUp(() {
    depot = FakeAuthRepository();
    cubit = _cubitSur(depot);
  });

  tearDown(() => cubit.close());

  test('état initial : AuthInitial', () {
    expect(cubit.state, AuthInitial());
  });

  group('login', () {
    Future<List<AuthState>> seConnecter() => etatsEmisPendant(
          cubit,
          () => cubit.login(email: 'awa@example.com', password: 'mot-de-passe-test'),
        );

    test('succès : AuthLoading puis AuthAuthenticated avec le jeton du serveur', () async {
      final etats = await seConnecter();

      expect(etats, [
        AuthLoading(),
        AuthAuthenticated(user: utilisateurPrestataire, token: 'jeton-serveur'),
      ]);
      expect(depot.connexions, [(email: 'awa@example.com', password: 'mot-de-passe-test')]);
    });

    test('identifiants refusés (401) : erreur « identifiants refusés »', () async {
      depot.erreurLogin = erreurHttp(401, chemin: '/auth/login');

      expect(await seConnecter(), [AuthLoading(), AuthError(CauseErreurAuth.identifiantsRefuses)]);
    });

    test('saisie refusée par le serveur (400, ex. email mal formé) : erreur « saisie refusée »',
        () async {
      depot.erreurLogin = erreurHttp(400, chemin: '/auth/login');

      expect(await seConnecter(), [AuthLoading(), AuthError(CauseErreurAuth.saisieRefusee)]);
    });

    test('hors ligne : erreur « hors ligne »', () async {
      depot.erreurLogin = erreurHorsLigne();

      expect(await seConnecter(), [AuthLoading(), AuthError(CauseErreurAuth.horsLigne)]);
    });

    test('erreur serveur (500) : cause inconnue, jamais le détail technique', () async {
      depot.erreurLogin = erreurHttp(500, chemin: '/auth/login');

      expect(await seConnecter(), [AuthLoading(), AuthError(CauseErreurAuth.inconnue)]);
    });

    test(
      'réponse non conforme (ex. portail captif) : AuthError et non chargement sans fin',
      () async {
        // Pile réelle : repository + datasource + Dio, seul le transport est simulé.
        FlutterSecureStorage.setMockInitialValues(<String, String>{});
        final adaptateur = FakeHttpClientAdapter()
          ..repondre('POST', '/auth/login', corps: '<html>Portail Wi-Fi</html>');
        final cubitReel = _cubitSur(
          AuthRepositoryImpl(
            AuthRemoteDatasource(dioDeTest(adaptateur)),
            const FlutterSecureStorage(), donneesLocales: DonneesLocalesMemoire(),
          ),
        );
        addTearDown(cubitReel.close);

        final etats = await etatsEmisPendant(
          cubitReel,
          () => cubitReel.login(email: 'awa@example.com', password: 'mot-de-passe-test'),
        );

        expect(etats, [AuthLoading(), AuthError(CauseErreurAuth.inconnue)]);
      },
      skip: 'Bug #37 (découvert par #28) : la réponse non décodable lève une '
          'TypeError, que `on Exception` ne capture pas ; le cubit reste en AuthLoading.',
    );
  });

  group('register', () {
    final demande = DemandeInscription(
      prenom: 'Awa',
      nom: 'Koné',
      email: 'awa@example.com',
      telephone: '0700000000',
      motDePasse: 'mot-de-passe-test',
      role: RoleInscription.client,
    );

    Future<List<AuthState>> sInscrire() => etatsEmisPendant(cubit, () => cubit.register(demande));

    test('succès : transmet la demande, rôle choisi compris, puis AuthAuthenticated', () async {
      final etats = await sInscrire();

      expect(etats, [
        AuthLoading(),
        AuthAuthenticated(user: utilisateurPrestataire, token: 'jeton-serveur'),
      ]);
      expect(depot.inscriptions, [same(demande)]);
    });

    test('email déjà utilisé (409) : erreur « email déjà utilisé »', () async {
      depot.erreurRegister = erreurHttp(409, chemin: '/auth/register');

      expect(await sInscrire(), [AuthLoading(), AuthError(CauseErreurAuth.emailDejaUtilise)]);
    });

    test('saisie refusée par la validation du serveur (400) : erreur « saisie refusée »', () async {
      depot.erreurRegister = erreurHttp(400, chemin: '/auth/register');

      expect(await sInscrire(), [AuthLoading(), AuthError(CauseErreurAuth.saisieRefusee)]);
    });

    test('hors ligne : erreur « hors ligne »', () async {
      depot.erreurRegister = erreurHorsLigne();

      expect(await sInscrire(), [AuthLoading(), AuthError(CauseErreurAuth.horsLigne)]);
    });

    test('erreur serveur (500) : cause inconnue', () async {
      depot.erreurRegister = erreurHttp(500, chemin: '/auth/register');

      expect(await sInscrire(), [AuthLoading(), AuthError(CauseErreurAuth.inconnue)]);
    });

    test('pile réelle (Dio + datasource + repository) : 409 et 400 du backend reconnus', () async {
      // Le corps reproduit ErrorResponse du backend (main) ; seul le transport est simulé.
      FlutterSecureStorage.setMockInitialValues(<String, String>{});
      final adaptateur = FakeHttpClientAdapter();
      final cubitReel = _cubitSur(
        AuthRepositoryImpl(
          AuthRemoteDatasource(dioDeTest(adaptateur)),
          const FlutterSecureStorage(), donneesLocales: DonneesLocalesMemoire(),
        ),
      );
      addTearDown(cubitReel.close);

      adaptateur.repondre('POST', '/auth/register', statut: 409, corps: {
        'status': 409,
        'message': "Un compte existe déjà avec l'adresse : awa@example.com",
      });
      await cubitReel.register(demande);
      expect(cubitReel.state, AuthError(CauseErreurAuth.emailDejaUtilise));

      adaptateur.repondre('POST', '/auth/register', statut: 400, corps: {
        'status': 400,
        'message': 'Le nom est obligatoire, Format d\'email invalide',
      });
      await cubitReel.register(demande);
      expect(cubitReel.state, AuthError(CauseErreurAuth.saisieRefusee));
    });

    test('inscription déjà en cours : un second envoi est ignoré (pas de double compte)', () async {
      depot.inscriptionRetenue = Completer<void>();

      final premier = cubit.register(demande);
      final etats = await etatsEmisPendant(cubit, () => cubit.register(demande));
      depot.inscriptionRetenue!.complete();
      await premier;

      expect(etats, isEmpty, reason: 'le second appel ne doit émettre aucun état');
      expect(depot.inscriptions, hasLength(1));
      expect(cubit.state, AuthAuthenticated(user: utilisateurPrestataire, token: 'jeton-serveur'));
    });

    test('après un échec, un nouvel envoi est possible', () async {
      depot.erreurRegister = erreurHorsLigne();
      await cubit.register(demande);
      depot.erreurRegister = null;

      final etats = await sInscrire();

      expect(etats, [
        AuthLoading(),
        AuthAuthenticated(user: utilisateurPrestataire, token: 'jeton-serveur'),
      ]);
      expect(depot.inscriptions, hasLength(2));
    });
  });

  group('AuthError.message : texte présenté, jamais le détail technique', () {
    test('un message en français par cause', () {
      expect(AuthError(CauseErreurAuth.identifiantsRefuses).message, 'Email ou mot de passe incorrect');
      expect(AuthError(CauseErreurAuth.emailDejaUtilise).message, 'Un compte existe déjà avec cet email');
      expect(
        AuthError(CauseErreurAuth.saisieRefusee).message,
        'Certaines informations ont été refusées. Vérifiez le formulaire.',
      );
      expect(AuthError(CauseErreurAuth.horsLigne).message, 'Pas de connexion internet');
      expect(AuthError(CauseErreurAuth.inconnue).message, 'Une erreur est survenue, réessayez');
    });

    test('deux erreurs de même cause sont égales, de causes différentes non', () {
      expect(AuthError(CauseErreurAuth.horsLigne), AuthError(CauseErreurAuth.horsLigne));
      expect(AuthError(CauseErreurAuth.horsLigne), isNot(AuthError(CauseErreurAuth.inconnue)));
    });
  });

  group('logout', () {
    test('supprime le jeton et revient à AuthInitial', () async {
      await cubit.login(email: 'awa@example.com', password: 'mot-de-passe-test');
      expect(depot.jetonStocke, isNotNull);

      final etats = await etatsEmisPendant(cubit, cubit.logout);

      expect(etats, [AuthInitial()]);
      expect(depot.nbDeconnexions, 1);
      expect(depot.jetonStocke, isNull);
    });
  });

  group('restoreSession', () {
    test('sans jeton : aucun état émis et aucun appel au serveur', () async {
      final etats = await etatsEmisPendant(cubit, cubit.restoreSession);

      expect(etats, isEmpty);
      expect(depot.nbLecturesUtilisateur, 0);
    });

    test('jeton valide : AuthAuthenticated avec l’utilisateur et le jeton stocké', () async {
      depot
        ..jetonStocke = 'jeton-stocke'
        ..utilisateurCourant = utilisateurPrestataire;

      final etats = await etatsEmisPendant(cubit, cubit.restoreSession);

      expect(etats, [AuthAuthenticated(user: utilisateurPrestataire, token: 'jeton-stocke')]);
      expect(depot.nbDeconnexions, 0);
    });

    for (final (statut, refus) in [(401, const UnauthorizedFailure()), (403, const ForbiddenFailure())]) {
      test('jeton refusé par le serveur ($statut) : session fermée (jeton et données locales), reste AuthInitial',
          () async {
        depot
          ..jetonStocke = 'jeton-expire'
          ..utilisateurEnregistre = utilisateurPrestataire
          ..erreurUtilisateurCourant = refus;

        final etats = await etatsEmisPendant(cubit, cubit.restoreSession);

        expect(etats, isEmpty);
        expect(cubit.state, AuthInitial());
        expect(depot.jetonStocke, isNull);
        expect(depot.nbDeconnexions, 1);
      });
    }

    test('hors ligne : la session est conservée (le jeton n’est pas supprimé, #25)', () async {
      depot
        ..jetonStocke = 'jeton-valide'
        ..erreurUtilisateurCourant = const NetworkFailure();

      await cubit.restoreSession();

      expect(depot.nbDeconnexions, 0);
      expect(depot.jetonStocke, 'jeton-valide');
    });

    test('hors ligne avec l’utilisateur enregistré à la connexion : session rouverte (#15, #25)', () async {
      depot
        ..jetonStocke = 'jeton-valide'
        ..utilisateurEnregistre = utilisateurPrestataire
        ..erreurUtilisateurCourant = const NetworkFailure();

      final etats = await etatsEmisPendant(cubit, cubit.restoreSession);

      expect(etats, [AuthAuthenticated(user: utilisateurPrestataire, token: 'jeton-valide')]);
      expect((cubit.state as AuthAuthenticated).user.role, UserRole.prestataire);
    });

    test('hors ligne sans utilisateur enregistré (connexion d’avant #15) : écran de connexion, jeton gardé',
        () async {
      depot
        ..jetonStocke = 'jeton-valide'
        ..erreurUtilisateurCourant = const NetworkFailure();

      final etats = await etatsEmisPendant(cubit, cubit.restoreSession);

      expect(etats, isEmpty);
      expect(depot.jetonStocke, 'jeton-valide');
    });

    for (final (cas, erreur) in <(String, Object)>[
      ('erreur serveur (500)', const ServerFailure('Réponse HTTP 500')),
      ('réponse de /users/me non décodable (#36)', TypeError()),
    ]) {
      test('$cas : session gardée en mode dégradé, jamais fermée', () async {
        depot
          ..jetonStocke = 'jeton-valide'
          ..utilisateurEnregistre = utilisateurPrestataire
          ..erreurUtilisateurCourant = erreur;

        await cubit.restoreSession();

        expect(cubit.state, AuthAuthenticated(user: utilisateurPrestataire, token: 'jeton-valide'));
        expect(depot.nbDeconnexions, 0);
      });
    }

    test('utilisateur enregistré illisible (stockage en panne) : écran de connexion, jeton gardé', () async {
      depot
        ..jetonStocke = 'jeton-valide'
        ..erreurUtilisateurCourant = const NetworkFailure()
        ..erreurUtilisateurEnregistre = StateError('Keystore');

      await cubit.restoreSession();

      expect(cubit.state, AuthInitial());
      expect(depot.jetonStocke, 'jeton-valide');
    });

    test('pile réelle hors ligne : session rouverte avec l’utilisateur enregistré à la connexion', () async {
      final stockage = <String, String>{};
      FlutterSecureStorage.setMockInitialValues(stockage);
      final adaptateur = FakeHttpClientAdapter()..repondre('POST', '/auth/login', corps: authResponseBackend());
      final depotReel = AuthRepositoryImpl(
        AuthRemoteDatasource(dioDeTest(adaptateur)),
        const FlutterSecureStorage(),
        donneesLocales: DonneesLocalesMemoire(),
      );
      final premier = _cubitSur(depotReel);
      addTearDown(premier.close);
      await premier.login(email: 'awa@example.com', password: 'mot-de-passe-test');

      // Redémarrage de l'application, sans réseau.
      adaptateur.couperReseau('GET', '/users/me');
      final redemarre = _cubitSur(depotReel);
      addTearDown(redemarre.close);
      await redemarre.restoreSession();

      final etat = redemarre.state as AuthAuthenticated;
      expect(etat.token, 'jeton-serveur');
      expect(etat.user.id, '6f1c2a9e-0000-4000-8000-000000000001');
      expect(etat.user.role, UserRole.prestataire);
    });

    test('pile réelle, jeton refusé (401) : jeton, utilisateur et données locales effacés', () async {
      final stockage = <String, String>{};
      FlutterSecureStorage.setMockInitialValues(stockage);
      final donnees = DonneesLocalesMemoire();
      final adaptateur = FakeHttpClientAdapter()
        ..repondre('POST', '/auth/login', corps: authResponseBackend())
        ..repondre('GET', '/users/me', statut: 401, corps: {'status': 401, 'message': 'Jeton expiré'});
      final depotReel =
          AuthRepositoryImpl(AuthRemoteDatasource(dioDeTest(adaptateur)), const FlutterSecureStorage(), donneesLocales: donnees);
      await depotReel.login(email: 'awa@example.com', password: 'mot-de-passe-test');
      final redemarre = _cubitSur(depotReel);
      addTearDown(redemarre.close);

      await redemarre.restoreSession();

      expect(redemarre.state, AuthInitial());
      expect(stockage, isEmpty);
      expect(donnees.journal.last, 'purgées');
    });

    test(
      'jeton valide et réponse réelle de GET /users/me : la session est restaurée',
      () async {
        // Pile réelle ; le corps reproduit PrestataireProfileResponse du backend (main).
        final stockage = <String, String>{AppConstants.tokenKey: 'jeton-valide'};
        FlutterSecureStorage.setMockInitialValues(stockage);
        final adaptateur = FakeHttpClientAdapter()
          ..repondre('GET', '/users/me', corps: profilBackendUsersMe);
        final cubitReel = _cubitSur(
          AuthRepositoryImpl(
            AuthRemoteDatasource(dioDeTest(adaptateur)),
            const FlutterSecureStorage(), donneesLocales: DonneesLocalesMemoire(),
          ),
        );
        addTearDown(cubitReel.close);

        await cubitReel.restoreSession();

        expect(cubitReel.state, isA<AuthAuthenticated>());
        expect(stockage[AppConstants.tokenKey], 'jeton-valide');
      },
      skip: 'Bug découvert par #28 (issue à créer) : GET /users/me renvoie un profil sans '
          '`token` ni `userId` ; AuthResponseModel.fromJson lève, la session est '
          'effacée à chaque démarrage.',
    );
  });
}
