import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/constants/app_constants.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/network/api_client.dart';
import 'package:kartier_mobile/features/chat/data/datasources/message_vocal_remote_datasource.dart';
import 'package:kartier_mobile/features/chat/data/repositories/message_vocal_repository_impl.dart';
import 'package:kartier_mobile/features/chat/domain/entities/audio_vocal.dart';
import 'package:kartier_mobile/features/chat/domain/entities/enregistrement_vocal.dart';

import '../../../helpers/fake_http_client_adapter.dart';
import '../../../helpers/formulaire_multipart.dart';
import '../fakes/reponses_backend_chat.dart';

/// Contenu d'un enregistrement : octets quelconques, dont un zéro et des octets hauts, pour prouver que
/// le fichier part sans aucune transformation (ni encodage texte, ni fin de ligne).
final _octetsEnregistrement = Uint8List.fromList([
  0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70, 0x6D, 0x70, 0x34, 0x32, // ftyp mp42
  0x0D, 0x0A, 0xFF, 0xFE, 0x00, 0x80, 0x7F, 0x2D, 0x2D, 0x0D, 0x0A, 0x41,
  for (var i = 0; i < 70000; i++) i % 251,
]);

const _audioM1 = AudioVocal(duree: Duration(milliseconds: 12340), typeMime: 'audio/mp4', chemin: '/api/v1/messages/audio/m1');

void main() {
  late Directory dossier;
  late FakeHttpClientAdapter adaptateur;
  late MessageVocalRepositoryImpl depot;
  late EnregistrementVocal enregistrement;

  setUp(() {
    dossier = Directory.systemTemp.createTempSync('kartier-vocal-');
    final fichier = File('${dossier.path}/enregistrement.m4a')..writeAsBytesSync(_octetsEnregistrement);
    enregistrement = EnregistrementVocal(
      chemin: fichier.path,
      duree: const Duration(seconds: 12),
      taille: _octetsEnregistrement.length,
    );
    adaptateur = FakeHttpClientAdapter();
    depot = MessageVocalRepositoryImpl(MessageVocalRemoteDatasource(dioDeTest(adaptateur)));
  });

  tearDown(() => dossier.deleteSync(recursive: true));

  group('envoyer : POST /messages/audio', () {
    test('formulaire multipart : champ conversationId puis partie audio, octets du fichier exacts', () async {
      adaptateur.repondre('POST', '/messages/audio', statut: 201, corps: messageVocalBackend('m1', auteurId: 'u-client-1'));

      await depot.envoyer(conversationId: 'conv-1', enregistrement: enregistrement);

      final requete = adaptateur.derniere('POST', '/messages/audio');
      final typeContenu = requete.headers[Headers.contentTypeHeader] as String;
      expect(typeContenu, startsWith('multipart/form-data; boundary='));
      final parties = lirePartiesMultipart(adaptateur.corpsDe(requete), typeContenu);
      expect(parties, hasLength(2));

      final conversation = parties[0];
      expect(conversation.entetes['content-disposition'], 'form-data; name="conversationId"');
      expect(conversation.entetes.containsKey('content-type'), isFalse);
      expect(String.fromCharCodes(conversation.contenu), 'conv-1');

      final audio = parties[1];
      expect(audio.entetes['content-disposition'], 'form-data; name="audio"; filename="message-vocal.m4a"');
      expect(audio.entetes['content-type'], 'audio/mp4');
      expect(audio.contenu, _octetsEnregistrement);
    });

    test('aucune durée déclarée : le serveur la mesure lui-même', () async {
      adaptateur.repondre('POST', '/messages/audio', statut: 201, corps: messageVocalBackend('m1', auteurId: 'u-client-1'));

      await depot.envoyer(conversationId: 'conv-1', enregistrement: enregistrement);

      final requete = adaptateur.derniere('POST', '/messages/audio');
      final parties = lirePartiesMultipart(adaptateur.corpsDe(requete), requete.headers[Headers.contentTypeHeader] as String);
      expect(parties.map((p) => p.entetes['content-disposition']), isNot(contains(contains('duree'))));
      expect(requete.queryParameters, isEmpty);
    });

    test('rend le message vocal enregistré par le serveur', () async {
      adaptateur.repondre('POST', '/messages/audio',
          statut: 201, corps: messageVocalBackend('m1', auteurId: 'u-client-1', dureeMs: 12340));

      final message = await depot.envoyer(conversationId: 'conv-1', enregistrement: enregistrement);

      expect(message.id, 'm1');
      expect(message.auteurId, 'u-client-1');
      expect(message.audio, _audioM1);
    });

    test('progression : parts croissantes de 0 à 1, la dernière à 1', () async {
      adaptateur.repondre('POST', '/messages/audio', statut: 201, corps: messageVocalBackend('m1'));
      final parts = <double>[];

      await depot.envoyer(conversationId: 'conv-1', enregistrement: enregistrement, progression: parts.add);

      expect(parts, isNotEmpty);
      expect(parts.last, 1.0);
      for (var i = 1; i < parts.length; i++) {
        expect(parts[i], greaterThanOrEqualTo(parts[i - 1]));
      }
      expect(parts.every((p) => p >= 0 && p <= 1), isTrue);
    });

    test('délai d’envoi borné (réseau tenu pour coupé au-delà)', () async {
      adaptateur.repondre('POST', '/messages/audio', statut: 201, corps: messageVocalBackend('m1'));

      await depot.envoyer(conversationId: 'conv-1', enregistrement: enregistrement);

      expect(adaptateur.derniere('POST', '/messages/audio').sendTimeout, MessageVocalRemoteDatasource.delaiEnvoi);
      expect(MessageVocalRemoteDatasource.delaiEnvoi, const Duration(minutes: 2));
    });

    group('refus du serveur traduits en Failure typées, avec son motif', () {
      final cas = <(int, Map<String, dynamic>?, Failure)>[
        (
          400,
          erreurBackend(400, 'Le message vocal dépasse 60 secondes (durée mesurée : 61,1 s)'),
          const ValidationFailure('Le message vocal dépasse 60 secondes (durée mesurée : 61,1 s)'),
        ),
        (401, null, const UnauthorizedFailure()),
        (403, erreurBackend(403, 'Conversation inaccessible'), const ForbiddenFailure()),
        (
          413,
          erreurBackend(413, 'Le message vocal dépasse la taille maximale de 2 Mo'),
          const PayloadTooLargeFailure('Le message vocal dépasse la taille maximale de 2 Mo'),
        ),
        (
          415,
          erreurBackend(415, 'Type de contenu non pris en charge'),
          const UnsupportedMediaTypeFailure('Type de contenu non pris en charge'),
        ),
        (500, null, const ServerFailure('Réponse HTTP 500')),
      ];
      for (final (statut, corps, attendu) in cas) {
        test('$statut → ${attendu.runtimeType}', () async {
          adaptateur.repondre('POST', '/messages/audio', statut: statut, corps: corps);

          await expectLater(depot.envoyer(conversationId: 'conv-1', enregistrement: enregistrement), throwsA(attendu));
        });
      }
    });

    test('hors ligne : NetworkFailure', () async {
      adaptateur.couperReseau('POST', '/messages/audio');

      await expectLater(
        depot.envoyer(conversationId: 'conv-1', enregistrement: enregistrement),
        throwsA(const NetworkFailure()),
      );
    });

    group('réponse incohérente : ServerFailure, aucun message inventé', () {
      test('message texte rendu pour un envoi vocal', () async {
        adaptateur.repondre('POST', '/messages/audio', statut: 201, corps: messageTexteBackend('m1'));

        await expectLater(
          depot.envoyer(conversationId: 'conv-1', enregistrement: enregistrement),
          throwsA(isA<ServerFailure>()),
        );
      });

      test('message d’une autre conversation', () async {
        adaptateur.repondre('POST', '/messages/audio',
            statut: 201, corps: messageVocalBackend('m1', conversationId: 'conv-2'));

        await expectLater(
          depot.envoyer(conversationId: 'conv-1', enregistrement: enregistrement),
          throwsA(isA<ServerFailure>()),
        );
      });

      test('corps illisible', () async {
        adaptateur.repondre('POST', '/messages/audio', statut: 201, corps: {'id': 'm1'});

        await expectLater(
          depot.envoyer(conversationId: 'conv-1', enregistrement: enregistrement),
          throwsA(isA<ServerFailure>()),
        );
      });
    });
  });

  group('lire : GET du chemin d’écoute donné par le serveur', () {
    final octetsAudio = Uint8List.fromList([0x00, 0x00, 0x00, 0x20, 0x66, 0x74, 0x79, 0x70, 0x0D, 0x0A, 0xFF, 0x00]);

    test('chemin relatif à l’API : octets exacts, en binaire', () async {
      adaptateur.repondreOctets('GET', '/messages/audio/m1', octetsAudio, typeContenu: 'audio/mp4');

      final octets = await depot.lire(_audioM1);

      expect(octets, octetsAudio);
      final requete = adaptateur.derniere('GET', '/messages/audio/m1');
      expect(requete.responseType, ResponseType.bytes);
      expect(requete.uri.toString(), 'http://kartier.test/api/v1/messages/audio/m1');
    });

    test('client de l’application : le jeton du participant accompagne l’écoute', () async {
      FlutterSecureStorage.setMockInitialValues(<String, String>{AppConstants.tokenKey: 'jeton-participant'});
      final client = ApiClient(const FlutterSecureStorage(), configuration: configurationDeTest);
      client.dio.httpClientAdapter = adaptateur;
      final depotReel = MessageVocalRepositoryImpl(MessageVocalRemoteDatasource(client.dio));
      adaptateur.repondreOctets('GET', '/messages/audio/m1', octetsAudio, typeContenu: 'audio/mp4');

      await depotReel.lire(_audioM1);

      final requete = adaptateur.derniere('GET', '/messages/audio/m1');
      expect(requete.headers['Authorization'], 'Bearer jeton-participant');
      expect(requete.uri.path, '/api/v1/messages/audio/m1');
    });

    // Le jeton n'accompagne jamais une requête hors de l'API : un chemin qui en sortirait est refusé
    // AVANT tout échange.
    for (final chemin in [
      '/autre/messages/audio/m1',
      '/api/v10/messages/audio/m1',
      '/api/v1',
      '/api/v1/',
      '/api/v1/../admin/users',
      '/api/v1/messages/%2E%2E/%2E%2E/admin',
      '/api/v1/./messages/audio/m1',
      '/api/v1/messages/audio/m1?jeton=1',
      '/api/v1/messages/audio/m1#fragment',
      'https://ailleurs.example/api/v1/messages/audio/m1',
      '//ailleurs.example/api/v1/messages/audio/m1',
      'api/v1/messages/audio/m1',
      'xapi/v1/messages/audio/m1',
    ]) {
      test('chemin « $chemin » : refusé sans aucune requête', () async {
        final audio = AudioVocal(duree: const Duration(seconds: 3), typeMime: 'audio/mp4', chemin: chemin);

        await expectLater(depot.lire(audio), throwsA(isA<ServerFailure>()));
        expect(adaptateur.requetes, isEmpty);
      });
    }

    final refus = <(int, Failure)>[
      (401, const UnauthorizedFailure()),
      (403, const ForbiddenFailure()),
      (404, const NotFoundFailure('Ressource introuvable')),
      (500, const ServerFailure('Réponse HTTP 500')),
    ];
    for (final (statut, attendu) in refus) {
      test('$statut → ${attendu.runtimeType}', () async {
        adaptateur.repondre('GET', '/messages/audio/m1', statut: statut, corps: erreurBackend(statut, 'Message inaccessible'));

        await expectLater(depot.lire(_audioM1), throwsA(attendu));
      });
    }

    test('hors ligne : NetworkFailure', () async {
      adaptateur.couperReseau('GET', '/messages/audio/m1');

      await expectLater(depot.lire(_audioM1), throwsA(const NetworkFailure()));
    });

    test('fichier vide : ServerFailure', () async {
      adaptateur.repondreOctets('GET', '/messages/audio/m1', const [], typeContenu: 'audio/mp4');

      await expectLater(depot.lire(_audioM1), throwsA(isA<ServerFailure>()));
    });
  });
}
