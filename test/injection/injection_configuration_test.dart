import 'dart:async';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/configuration/configuration_serveur.dart';
import 'package:kartier_mobile/core/configuration/mode_compilation.dart';
import 'package:kartier_mobile/core/network/api_client.dart';
import 'package:kartier_mobile/features/chat/data/datasources/chat_remote_datasource.dart';
import 'package:kartier_mobile/injection/injection.dart';

// Le vrai graphe de dépendances (#22) : la configuration lue au démarrage est la seule source de l'adresse de l'API et
// de celle du temps réel. `test()` simples, sans binding de widgets : la poignée de main STOMP part réellement sur la
// boucle locale.

void main() {
  late HttpServer serveur;
  late StreamIterator<HttpRequest> requetes;
  late ConfigurationServeur configuration;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    serveur = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    requetes = StreamIterator(serveur);
    configuration =
        ConfigurationServeur.depuis('http://127.0.0.1:${serveur.port}/kartier', mode: ModeCompilation.debug);
    await configureDependencies(configuration);
  });

  tearDown(() async {
    await getIt.reset();
    await requetes.cancel();
    await serveur.close(force: true);
  });

  test('la configuration reçue est enregistrée telle quelle', () {
    expect(getIt<ConfigurationServeur>(), same(configuration));
  });

  test('ApiClient : baseUrl = urlApi de la configuration', () {
    expect(getIt<ApiClient>().dio.options.baseUrl, 'http://127.0.0.1:${serveur.port}/kartier/api/v1');
  });

  test('ChatRemoteDatasource fournie au chat : poignée de main STOMP sur <racine>/ws de la configuration', () async {
    final datasource = getIt<ChatRemoteDatasource>();
    addTearDown(datasource.disconnect);

    datasource.connectToConversation(conversationId: 'conv-1', token: 'jeton-test', onMessage: (_) {});
    expect(await requetes.moveNext().timeout(const Duration(seconds: 10)), isTrue);
    final requete = requetes.current;
    requete.response.statusCode = HttpStatus.notFound;
    unawaited(requete.response.close());

    expect(requete.uri.path, matches(RegExp(r'^/kartier/ws/\d{3}/[a-z0-5]{8}/websocket$')));
  });
}
