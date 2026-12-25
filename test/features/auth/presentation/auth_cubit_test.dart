import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/constants/app_constants.dart';
import 'package:kartier_mobile/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:kartier_mobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:kartier_mobile/features/auth/domain/entities/user.dart';
import 'package:kartier_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:kartier_mobile/features/auth/domain/usecases/login_usecase.dart';
import 'package:kartier_mobile/features/auth/domain/usecases/register_usecase.dart';
import 'package:kartier_mobile/features/auth/presentation/viewmodels/auth_cubit.dart';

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

    test('identifiants refusés (401) : « Email ou mot de passe incorrect »', () async {
      depot.erreurLogin = erreurHttp(401, chemin: '/auth/login');

      expect(await seConnecter(), [AuthLoading(), AuthError('Email ou mot de passe incorrect')]);
    });

    test('hors ligne : « Pas de connexion internet »', () async {
      depot.erreurLogin = erreurHorsLigne();

      expect(await seConnecter(), [AuthLoading(), AuthError('Pas de connexion internet')]);
    });

    test('erreur serveur (500) : message générique, jamais le détail technique', () async {
      depot.erreurLogin = erreurHttp(500, chemin: '/auth/login');

      expect(await seConnecter(), [AuthLoading(), AuthError('Une erreur est survenue, réessayez')]);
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
            const FlutterSecureStorage(),
          ),
        );
        addTearDown(cubitReel.close);

        final etats = await etatsEmisPendant(
          cubitReel,
          () => cubitReel.login(email: 'awa@example.com', password: 'mot-de-passe-test'),
        );

        expect(etats, [AuthLoading(), AuthError('Une erreur est survenue, réessayez')]);
      },
      skip: 'Bug découvert par #28 (issue à créer) : la réponse non décodable lève une '
          'TypeError, que `on Exception` ne capture pas ; le cubit reste en AuthLoading.',
    );
  });

  group('register', () {
    Future<List<AuthState>> sInscrire() => etatsEmisPendant(
          cubit,
          () => cubit.register(
            nom: 'Awa Koné',
            email: 'awa@example.com',
            telephone: '0700000000',
            password: 'mot-de-passe-test',
            role: UserRole.client,
          ),
        );

    test('succès : transmet tous les champs, dont le rôle choisi, puis AuthAuthenticated', () async {
      final etats = await sInscrire();

      expect(etats, [
        AuthLoading(),
        AuthAuthenticated(user: utilisateurPrestataire, token: 'jeton-serveur'),
      ]);
      expect(depot.inscriptions, [
        (
          nom: 'Awa Koné',
          email: 'awa@example.com',
          telephone: '0700000000',
          password: 'mot-de-passe-test',
          role: UserRole.client,
        ),
      ]);
    });

    test('email déjà utilisé (409) : « Un compte existe déjà avec cet email »', () async {
      depot.erreurRegister = erreurHttp(409, chemin: '/auth/register');

      expect(await sInscrire(), [AuthLoading(), AuthError('Un compte existe déjà avec cet email')]);
    });

    test('hors ligne : « Pas de connexion internet »', () async {
      depot.erreurRegister = erreurHorsLigne();

      expect(await sInscrire(), [AuthLoading(), AuthError('Pas de connexion internet')]);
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

    test('jeton refusé par le serveur (401) : jeton supprimé, reste AuthInitial', () async {
      depot
        ..jetonStocke = 'jeton-expire'
        ..erreurUtilisateurCourant = erreurHttp(401, chemin: '/users/me');

      final etats = await etatsEmisPendant(cubit, cubit.restoreSession);

      expect(etats, isEmpty);
      expect(cubit.state, AuthInitial());
      expect(depot.jetonStocke, isNull);
    });

    test(
      'hors ligne : la session est conservée (le jeton n’est pas supprimé)',
      () async {
        depot
          ..jetonStocke = 'jeton-valide'
          ..erreurUtilisateurCourant = erreurHorsLigne();

        await cubit.restoreSession();

        expect(depot.nbDeconnexions, 0);
        expect(depot.jetonStocke, 'jeton-valide');
      },
      skip: 'Bug connu #25 : toute erreur, réseau comprise, supprime le jeton.',
    );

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
            const FlutterSecureStorage(),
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
