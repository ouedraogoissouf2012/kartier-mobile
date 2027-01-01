import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/network/api_client.dart';
import 'package:kartier_mobile/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:kartier_mobile/features/auth/data/repositories/auth_repository_impl.dart';

import '../../features/auth/fakes/reponses_backend_auth.dart';
import '../../helpers/donnees_locales_memoire.dart';
import '../../helpers/fake_http_client_adapter.dart';

void main() {
  late FakeHttpClientAdapter adaptateur;
  late Map<String, String> stockage;
  late ApiClient client;

  setUp(() {
    adaptateur = FakeHttpClientAdapter()..repondre('GET', '/ping', corps: {'ok': true});
    stockage = <String, String>{};
    FlutterSecureStorage.setMockInitialValues(stockage);
    client = ApiClient(const FlutterSecureStorage(), configuration: configurationDeTest);
    // Seul le transport est remplacé : l'intercepteur d'ApiClient reste le vrai.
    client.dio.httpClientAdapter = adaptateur;
  });

  test('sans jeton : la requête part sans en-tête Authorization', () async {
    await client.dio.get<dynamic>('/ping');

    expect(adaptateur.derniere('GET', '/ping').headers, isNot(contains('Authorization')));
  });

  test('le jeton enregistré à la connexion est envoyé sur les requêtes suivantes', () async {
    adaptateur.repondre('POST', '/auth/login', corps: authResponseBackend());
    final depot = AuthRepositoryImpl(AuthRemoteDatasource(client.dio), const FlutterSecureStorage(), donneesLocales: DonneesLocalesMemoire());

    await depot.login(email: 'awa@example.com', password: 'mot-de-passe-test');
    await client.dio.get<dynamic>('/ping');

    expect(adaptateur.derniere('GET', '/ping').headers['Authorization'], 'Bearer jeton-serveur');
  });

  test('après déconnexion, plus aucun jeton n’est envoyé', () async {
    adaptateur.repondre('POST', '/auth/login', corps: authResponseBackend());
    final depot = AuthRepositoryImpl(AuthRemoteDatasource(client.dio), const FlutterSecureStorage(), donneesLocales: DonneesLocalesMemoire());
    await depot.login(email: 'awa@example.com', password: 'mot-de-passe-test');

    await depot.logout();
    await client.dio.get<dynamic>('/ping');

    expect(adaptateur.derniere('GET', '/ping').headers, isNot(contains('Authorization')));
  });
}
