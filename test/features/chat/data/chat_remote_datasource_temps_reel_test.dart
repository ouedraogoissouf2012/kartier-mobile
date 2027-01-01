import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/configuration/configuration_serveur.dart';
import 'package:kartier_mobile/core/configuration/mode_compilation.dart';
import 'package:kartier_mobile/features/chat/data/datasources/chat_remote_datasource.dart';
import 'package:stomp_dart_client/stomp_config.dart';

// Connexion temps réel du chat (STOMP sur SockJS) : son adresse est celle de la configuration du serveur (#22).
// Fichier en `test()` simples, sans binding de widgets : le WebSocket de dart:io est le vrai, la poignée de main
// part réellement sur la boucle locale, vers un serveur de test qui enregistre ce qu'il reçoit.

/// Forme de l'adresse de transport WebSocket que le client SockJS dérive de `…/ws` : `/ws/<serveur>/<session>/websocket`.
final _transportSockJs = RegExp(r'/ws/\d{3}/[a-z0-5]{8}/websocket$');

void main() {
  group('connectToConversation', () {
    late HttpServer serveur;
    late StreamIterator<HttpRequest> requetes;
    late ChatRemoteDatasource datasource;

    setUp(() async {
      serveur = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      requetes = StreamIterator(serveur);
    });

    tearDown(() async {
      datasource.disconnect();
      await requetes.cancel();
      await serveur.close(force: true);
    });

    Future<HttpRequest> premiereRequete() async {
      expect(await requetes.moveNext().timeout(const Duration(seconds: 10)), isTrue);
      final requete = requetes.current;
      // Poignée de main refusée : le client cesse d'attendre (sa reconnexion est coupée par disconnect).
      requete.response.statusCode = HttpStatus.notFound;
      unawaited(requete.response.close());
      return requete;
    }

    test('poignée de main WebSocket sur le point SockJS de la configuration (hôte, port, préfixe, /ws)', () async {
      final configuration = ConfigurationServeur.depuis('http://127.0.0.1:${serveur.port}/kartier',
          mode: ModeCompilation.debug);
      datasource = ChatRemoteDatasource(Dio(), configuration: configuration);

      datasource.connectToConversation(conversationId: 'conv-1', token: 'jeton-test', onMessage: (_) {});
      final requete = await premiereRequete();

      expect(WebSocketTransformer.isUpgradeRequest(requete), isTrue);
      expect(requete.uri.path, startsWith('/kartier/ws/'));
      expect(requete.uri.path, matches(_transportSockJs));
      expect(requete.headers.value(HttpHeaders.authorizationHeader), 'Bearer jeton-test');
    });

    test('sans préfixe : /ws à la racine du serveur, comme le point STOMP du backend', () async {
      datasource = ChatRemoteDatasource(Dio(),
          configuration: ConfigurationServeur.depuis('http://127.0.0.1:${serveur.port}', mode: ModeCompilation.debug));

      datasource.connectToConversation(conversationId: 'conv-1', token: 'jeton-test', onMessage: (_) {});
      final requete = await premiereRequete();

      expect(requete.uri.path, matches(RegExp('^${_transportSockJs.pattern}')));
    });
  });

  group('adresse de transport dérivée par le vrai client SockJS de stomp_dart_client', () {
    String transport(String serveur, ModeCompilation mode) =>
        StompConfig.SockJS(url: ConfigurationServeur.depuis(serveur, mode: mode).urlTempsReel.toString()).url;

    test('https → wss, même hôte, port par défaut', () {
      expect(transport('https://api.example.org', ModeCompilation.release),
          matches(RegExp(r'^wss://api\.example\.org/ws/\d{3}/[a-z0-5]{8}/websocket$')));
    });

    test('https avec port et préfixe → wss sur le même port, sous le préfixe', () {
      expect(transport('https://api.example.org:8443/kartier', ModeCompilation.release),
          matches(RegExp(r'^wss://api\.example\.org:8443/kartier/ws/\d{3}/[a-z0-5]{8}/websocket$')));
    });

    test('http (développement local) → ws', () {
      expect(transport('http://10.0.2.2:8080', ModeCompilation.debug),
          matches(RegExp(r'^ws://10\.0\.2\.2:8080/ws/\d{3}/[a-z0-5]{8}/websocket$')));
    });
  });
}
