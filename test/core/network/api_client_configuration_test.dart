import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/configuration/configuration_serveur.dart';
import 'package:kartier_mobile/core/configuration/mode_compilation.dart';
import 'package:kartier_mobile/core/network/api_client.dart';

// Adresse de l'API = celle de la configuration du serveur (#22), plus aucune constante. Fichier en `test()` simples,
// sans binding de widgets : le HttpClient de dart:io y est le vrai, la requête part réellement sur la boucle locale.

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues(<String, String>{}));

  test('baseUrl de Dio = urlApi de la configuration (préfixe de mandataire compris)', () {
    final configuration =
        ConfigurationServeur.depuis('https://api.example.org/kartier', mode: ModeCompilation.release);

    final client = ApiClient(const FlutterSecureStorage(), configuration: configuration);

    expect(client.dio.options.baseUrl, 'https://api.example.org/kartier/api/v1');
  });

  test('deux configurations, deux adresses : aucune valeur figée dans le client', () {
    final a = ApiClient(const FlutterSecureStorage(),
        configuration: ConfigurationServeur.depuis('http://10.0.2.2:8080', mode: ModeCompilation.debug));
    final b = ApiClient(const FlutterSecureStorage(),
        configuration: ConfigurationServeur.depuis('http://192.0.2.10:9090', mode: ModeCompilation.debug));

    expect(a.dio.options.baseUrl, 'http://10.0.2.2:8080/api/v1');
    expect(b.dio.options.baseUrl, 'http://192.0.2.10:9090/api/v1');
  });

  test('vraie requête : elle arrive sur l’hôte, le port et le chemin /api/v1/… de la configuration', () async {
    final serveur = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => serveur.close(force: true));
    final chemins = <String>[];
    serveur.listen((requete) async {
      chemins.add(requete.uri.path);
      requete.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'ok': true}));
      await requete.response.close();
    });
    final client = ApiClient(const FlutterSecureStorage(),
        configuration: ConfigurationServeur.depuis('http://127.0.0.1:${serveur.port}/kartier',
            mode: ModeCompilation.debug));

    final reponse = await client.dio.get<Map<String, dynamic>>('/notifications/count');

    expect(reponse.statusCode, 200);
    expect(reponse.data, {'ok': true});
    expect(chemins, ['/kartier/api/v1/notifications/count']);
  });
}
