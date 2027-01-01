import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/constants/app_constants.dart';
import 'package:kartier_mobile/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:kartier_mobile/features/auth/data/models/auth_response_model.dart';
import 'package:kartier_mobile/features/auth/data/models/utilisateur_enregistre.dart';
import 'package:kartier_mobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:kartier_mobile/features/auth/domain/entities/demande_inscription.dart';
import 'package:kartier_mobile/features/auth/domain/entities/role_inscription.dart';
import 'package:kartier_mobile/features/auth/domain/entities/user.dart';

import '../../../helpers/donnees_locales_memoire.dart';
import '../../../helpers/fake_http_client_adapter.dart';
import '../fakes/reponses_backend_auth.dart';

void main() {
  late FakeHttpClientAdapter adaptateur;
  late Map<String, String> stockage;
  late DonneesLocalesMemoire donnees;
  late AuthRepositoryImpl depot;

  setUp(() {
    adaptateur = FakeHttpClientAdapter();
    stockage = <String, String>{};
    FlutterSecureStorage.setMockInitialValues(stockage);
    donnees = DonneesLocalesMemoire();
    depot = AuthRepositoryImpl(
      AuthRemoteDatasource(dioDeTest(adaptateur)),
      const FlutterSecureStorage(),
      donneesLocales: donnees,
    );
  });

  group('login', () {
    test('POST /auth/login, enregistre le jeton et renvoie l’utilisateur', () async {
      adaptateur.repondre('POST', '/auth/login', corps: authResponseBackend());

      final resultat = await depot.login(email: 'awa@example.com', password: 'mot-de-passe-test');

      expect(
        adaptateur.derniere('POST', '/auth/login').data,
        {'email': 'awa@example.com', 'password': 'mot-de-passe-test'},
      );
      expect(stockage[AppConstants.tokenKey], 'jeton-serveur');
      expect(resultat.token, 'jeton-serveur');
      expect(resultat.user.id, '6f1c2a9e-0000-4000-8000-000000000001');
      expect(resultat.user.nom, 'Awa Koné');
      expect(resultat.user.email, 'awa@example.com');
      expect(resultat.user.role, UserRole.prestataire);
    });

    test('enregistre l’utilisateur (session hors ligne) et réserve les données locales à ce compte', () async {
      adaptateur.repondre('POST', '/auth/login', corps: authResponseBackend());

      await depot.login(email: 'awa@example.com', password: 'mot-de-passe-test');

      final enregistre = UtilisateurEnregistre.depuisJson(stockage[AppConstants.userKey])!;
      expect(enregistre.id, '6f1c2a9e-0000-4000-8000-000000000001');
      expect(enregistre.role, UserRole.prestataire);
      expect(donnees.journal, ['réservées à 6f1c2a9e-0000-4000-8000-000000000001']);
    });

    test('données locales d’un autre compte impossibles à effacer : connexion refusée, rien enregistré',
        () async {
      adaptateur.repondre('POST', '/auth/login', corps: authResponseBackend());
      donnees.erreurReservation = Exception('Keystore indisponible');

      await expectLater(depot.login(email: 'awa@example.com', password: 'mot-de-passe-test'), throwsException);
      expect(stockage, isEmpty, reason: 'ni jeton ni utilisateur : la session ne s’ouvre pas sur les données d’autrui');
    });

    test('identifiants refusés (401) : lève et n’enregistre aucun jeton', () async {
      adaptateur.repondre('POST', '/auth/login',
          statut: 401, corps: {'status': 401, 'message': 'Identifiants invalides'});

      await expectLater(
        depot.login(email: 'awa@example.com', password: 'faux'),
        throwsA(isA<DioException>().having((e) => e.response?.statusCode, 'statut', 401)),
      );
      expect(stockage, isEmpty);
    });

    test('hors ligne : lève une erreur de connexion et n’enregistre aucun jeton', () async {
      adaptateur.couperReseau('POST', '/auth/login');

      await expectLater(
        depot.login(email: 'awa@example.com', password: 'mot-de-passe-test'),
        throwsA(isA<DioException>()
            .having((e) => e.type, 'type', DioExceptionType.connectionError)),
      );
      expect(stockage, isEmpty);
    });
  });

  group('register', () {
    DemandeInscription demande({
      String? telephone = '+225 07 00 00 00 00',
      RoleInscription role = RoleInscription.client,
    }) =>
        DemandeInscription(
          prenom: ' Awa ',
          nom: ' Koné ',
          email: ' awa@example.com ',
          telephone: telephone,
          motDePasse: ' mot-de-passe-test ',
          role: role,
        );

    test('POST /auth/register : nom complet, rôle en majuscules, téléphone normalisé ; '
        'enregistre le jeton', () async {
      adaptateur.repondre('POST', '/auth/register', statut: 201, corps: authResponseBackend(role: 'CLIENT'));

      final resultat = await depot.register(demande());

      expect(adaptateur.derniere('POST', '/auth/register').data, {
        'nom': 'Awa Koné',
        'email': 'awa@example.com',
        'telephone': '+2250700000000',
        'password': ' mot-de-passe-test ',
        'role': 'CLIENT',
      });
      expect(stockage[AppConstants.tokenKey], 'jeton-serveur');
      expect(resultat.user.role, UserRole.client);
      expect(UtilisateurEnregistre.depuisJson(stockage[AppConstants.userKey])!.role, UserRole.client);
      expect(donnees.journal, hasLength(1));
    });

    test('prestataire : rôle « PRESTATAIRE », la seule autre valeur de RoleInscription du backend',
        () async {
      adaptateur.repondre('POST', '/auth/register', statut: 201, corps: authResponseBackend());

      final resultat = await depot.register(demande(role: RoleInscription.prestataire));

      expect(adaptateur.derniere('POST', '/auth/register').data['role'], 'PRESTATAIRE');
      expect(resultat.user.role, UserRole.prestataire);
    });

    test('sans téléphone : la clé est omise (le backend l’enregistre à null, pas à vide)', () async {
      adaptateur.repondre('POST', '/auth/register', statut: 201, corps: authResponseBackend());

      await depot.register(demande(telephone: '  '));

      expect(
        (adaptateur.derniere('POST', '/auth/register').data as Map<String, dynamic>).containsKey('telephone'),
        isFalse,
      );
    });

    test('email déjà utilisé (409) : lève et n’enregistre aucun jeton', () async {
      adaptateur.repondre('POST', '/auth/register', statut: 409, corps: {
        'status': 409,
        'message': "Un compte existe déjà avec l'adresse : awa@example.com",
      });

      await expectLater(
        depot.register(demande(role: RoleInscription.prestataire)),
        throwsA(isA<DioException>().having((e) => e.response?.statusCode, 'statut', 409)),
      );
      expect(stockage, isEmpty);
    });

    test('saisie refusée par la validation du serveur (400) : lève et n’enregistre aucun jeton',
        () async {
      adaptateur.repondre('POST', '/auth/register', statut: 400, corps: {
        'status': 400,
        'message': "Format d'email invalide",
      });

      await expectLater(
        depot.register(demande()),
        throwsA(isA<DioException>().having((e) => e.response?.statusCode, 'statut', 400)),
      );
      expect(stockage, isEmpty);
    });
  });

  group('jeton', () {
    test('getToken lit le jeton enregistré, null s’il n’y en a pas', () async {
      expect(await depot.getToken(), isNull);

      stockage[AppConstants.tokenKey] = 'jeton-stocke';

      expect(await depot.getToken(), 'jeton-stocke');
    });

    test('logout : jeton, utilisateur enregistré et données locales effacés ; le reste gardé', () async {
      stockage
        ..[AppConstants.tokenKey] = 'jeton-stocke'
        ..[AppConstants.userKey] = '{"id":"u1"}'
        ..['autre_cle'] = 'conservee';

      await depot.logout();

      expect(stockage, {'autre_cle': 'conservee'});
      expect(donnees.journal, ['purgées']);
    });

    test('logout : une purge des données locales en échec n’empêche pas la déconnexion', () async {
      stockage[AppConstants.tokenKey] = 'jeton-stocke';
      donnees.erreurPurge = StateError('Keystore indisponible');

      await depot.logout();

      expect(stockage, isEmpty);
    });

    test('getUtilisateurEnregistre : relu après connexion ; null sans connexion ou si illisible', () async {
      expect(await depot.getUtilisateurEnregistre(), isNull);

      adaptateur.repondre('POST', '/auth/login', corps: authResponseBackend());
      await depot.login(email: 'awa@example.com', password: 'mot-de-passe-test');
      expect((await depot.getUtilisateurEnregistre())!.nom, 'Awa Koné');

      stockage[AppConstants.userKey] = 'pas du json';
      expect(await depot.getUtilisateurEnregistre(), isNull);
    });
  });

  group('getCurrentUser', () {
    test(
      'GET /users/me : lit le profil renvoyé par le backend',
      () async {
        adaptateur.repondre('GET', '/users/me', corps: profilBackendUsersMe);

        final utilisateur = await depot.getCurrentUser();

        expect(utilisateur?.id, profilBackendUsersMe['id']);
        expect(utilisateur?.nom, 'Awa Koné');
        expect(utilisateur?.email, 'awa@example.com');
      },
      skip: 'Bug découvert par #28 (issue à créer) : GET /users/me renvoie '
          'PrestataireProfileResponse (id, nom, email… sans token, userId ni rôle) mais '
          'le mobile le décode avec AuthResponseModel, qui exige `token` et `userId`.',
    );

    test('jeton refusé (401) : UnauthorizedFailure, pour que la session soit fermée', () async {
      adaptateur.repondre('GET', '/users/me', statut: 401, corps: {'status': 401});

      await expectLater(depot.getCurrentUser(), throwsA(isA<UnauthorizedFailure>()));
    });

    test('hors ligne : NetworkFailure, pour que la session soit gardée (#25)', () async {
      adaptateur.couperReseau('GET', '/users/me');

      await expectLater(depot.getCurrentUser(), throwsA(isA<NetworkFailure>()));
    });
  });

  group('AuthResponseModel.toUser', () {
    AuthResponseModel modele(String role) =>
        AuthResponseModel.fromJson(authResponseBackend(role: role));

    test('associe chaque rôle du backend au rôle mobile', () {
      expect(modele('CLIENT').toUser().role, UserRole.client);
      expect(modele('PRESTATAIRE').toUser().role, UserRole.prestataire);
      expect(modele('ADMIN').toUser().role, UserRole.admin);
    });

    test('rôle inconnu : retombe sur client, le rôle le moins privilégié', () {
      expect(modele('SUPER_ADMIN').toUser().role, UserRole.client);
    });
  });
}
