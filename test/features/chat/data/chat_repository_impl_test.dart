import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/constants/app_constants.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/hors_ligne/lecteur_avec_cache.dart';
import 'package:kartier_mobile/core/hors_ligne/lecture.dart';
import 'package:kartier_mobile/features/chat/data/datasources/chat_remote_datasource.dart';
import 'package:kartier_mobile/features/chat/data/models/message_model.dart';
import 'package:kartier_mobile/features/chat/data/repositories/chat_repository_impl.dart';
import 'package:kartier_mobile/features/chat/data/services/expediteur_messages_http.dart';
import 'package:kartier_mobile/features/chat/domain/entities/audio_vocal.dart';
import 'package:kartier_mobile/features/chat/domain/entities/envoi_message.dart';
import 'package:kartier_mobile/features/chat/domain/entities/etat_file_envois.dart';
import 'package:kartier_mobile/features/chat/domain/entities/message.dart';
import 'package:kartier_mobile/features/chat/domain/services/relais_envois.dart';

import '../../../helpers/cache_lectures_memoire.dart';
import '../../../helpers/fake_http_client_adapter.dart';
import '../fakes/fakes_file_envois.dart';

// Corps reproduisant le contrat du backend (MessageResponse, ConversationResponse).

Map<String, dynamic> _messageBackend(
  String id, {
  String contenu = 'Bonjour',
  String type = 'TEXT',
  Map<String, dynamic>? audio,
}) =>
    {
      'id': id,
      'conversationId': 'conv-1',
      'auteurId': 'u-presta-1',
      'auteurNom': 'Awa Koné',
      'contenu': contenu,
      'lu': true,
      'createdAt': '2026-12-25T10:30:00',
      'type': type,
      'audio': audio,
    };

Map<String, dynamic> _conversationBackend(String id, {Map<String, dynamic>? dernierMessage, String? demandeId}) => {
      'id': id,
      'clientId': 'u-client-1',
      'clientNom': 'Yao Kouassi',
      'prestataireId': 'u-presta-1',
      'prestataireNom': 'Awa Koné',
      'demandeId': demandeId,
      'dernierMessage': dernierMessage,
      'createdAt': '2026-12-24T09:00:00',
    };

/// Datasource réelle pour le REST ; seule la partie WebSocket est remplacée par
/// un enregistreur (aucune connexion STOMP n'est ouverte pendant les tests).
class _DatasourceAvecTempsReelEnregistre extends ChatRemoteDatasource {
  _DatasourceAvecTempsReelEnregistre(super.dio) : super(configuration: configurationDeTest);

  final List<({String conversationId, String token})> connexions = [];
  void Function(MessageModel)? _abonne;
  int nbDeconnexions = 0;

  bool get connecte => _abonne != null;

  void pousser(Map<String, dynamic> json) => _abonne!(MessageModel.fromJson(json));

  @override
  void connectToConversation({
    required String conversationId,
    required String token,
    required void Function(MessageModel) onMessage,
    void Function()? onConnected,
  }) {
    connexions.add((conversationId: conversationId, token: token));
    _abonne = onMessage;
  }

  @override
  void disconnect() {
    nbDeconnexions++;
    _abonne = null;
  }
}

Future<void> _laisserFiler() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late FakeHttpClientAdapter adaptateur;
  late Map<String, String> stockage;
  late _DatasourceAvecTempsReelEnregistre datasource;
  late CacheLecturesMemoire cache;
  late FileEnvoisMemoire file;
  late RelaisEnvois relais;
  late ChatRepositoryImpl depot;

  setUp(() {
    adaptateur = FakeHttpClientAdapter();
    stockage = <String, String>{AppConstants.tokenKey: 'jeton-stocke'};
    FlutterSecureStorage.setMockInitialValues(stockage);
    datasource = _DatasourceAvecTempsReelEnregistre(dioDeTest(adaptateur));
    cache = CacheLecturesMemoire();
    file = FileEnvoisMemoire();
    relais = RelaisEnvois(
      file: file,
      expediteur: ExpediteurMessagesHttp(datasource),
      planificateur: PlanificateurManuel(),
      reprises: () => const Stream<void>.empty(),
    );
    depot = ChatRepositoryImpl(
      datasource,
      const FlutterSecureStorage(),
      lecteur: LecteurAvecCache(cache),
      relais: relais,
    );
  });

  tearDown(() => relais.arreter());

  group('getConversations', () {
    test('GET /chat/conversations : décode les conversations, avec ou sans dernier message', () async {
      adaptateur.repondre('GET', '/chat/conversations', corps: [
        _conversationBackend('conv-1', dernierMessage: _messageBackend('m9', contenu: 'À demain'), demandeId: 'dem-1'),
        _conversationBackend('conv-2'),
      ]);

      final lecture = await depot.getConversations();
      final conversations = lecture.donnees;

      expect(lecture.provenance, const DuServeur());
      expect(conversations.map((c) => c.id), ['conv-1', 'conv-2']);
      final premiere = conversations.first;
      expect(premiere.clientId, 'u-client-1');
      expect(premiere.prestataireNom, 'Awa Koné');
      expect(premiere.demandeId, 'dem-1');
      expect(premiere.dernierMessage?.id, 'm9');
      expect(premiere.dernierMessage?.contenu, 'À demain');
      expect(premiere.createdAt, DateTime(2026, 12, 24, 9));
      expect(conversations.last.dernierMessage, isNull);
      expect(conversations.last.demandeId, isNull);
    });

    test('interlocuteurNom : le nom de l’autre participant', () async {
      adaptateur.repondre('GET', '/chat/conversations', corps: [_conversationBackend('conv-1')]);

      final conversation = (await depot.getConversations()).donnees.single;

      expect(conversation.interlocuteurNom('u-client-1'), 'Awa Koné');
      expect(conversation.interlocuteurNom('u-presta-1'), 'Yao Kouassi');
    });

    test('hors ligne : la copie de la dernière lecture réussie, avec sa date (#15)', () async {
      adaptateur.repondre('GET', '/chat/conversations', corps: [_conversationBackend('conv-1')]);
      await depot.getConversations();
      adaptateur.couperReseau('GET', '/chat/conversations');

      final lecture = await depot.getConversations();

      expect(lecture.donnees.single.id, 'conv-1');
      expect(lecture.donnees.single.prestataireNom, 'Awa Koné');
      expect(lecture.provenance,
          DuCache(enregistreLe: instantCopieDeTest, cause: CauseIndisponibilite.horsLigne));
    });

    test('hors ligne sans copie : NetworkFailure', () async {
      adaptateur.couperReseau('GET', '/chat/conversations');

      await expectLater(depot.getConversations(), throwsA(isA<NetworkFailure>()));
    });
  });

  group('openConversation', () {
    test('POST /chat/conversations avec le prestataire en paramètre, sans demande', () async {
      adaptateur.repondre('POST', '/chat/conversations', corps: _conversationBackend('conv-1'));

      final conversation = await depot.openConversation(prestataireId: 'u-presta-1');

      expect(adaptateur.derniere('POST', '/chat/conversations').queryParameters, {'prestataireId': 'u-presta-1'});
      expect(conversation.id, 'conv-1');
    });

    test('rattache la demande quand elle est fournie', () async {
      adaptateur.repondre('POST', '/chat/conversations', corps: _conversationBackend('conv-1', demandeId: 'dem-1'));

      await depot.openConversation(prestataireId: 'u-presta-1', demandeId: 'dem-1');

      expect(adaptateur.derniere('POST', '/chat/conversations').queryParameters,
          {'prestataireId': 'u-presta-1', 'demandeId': 'dem-1'});
    });

    // « Contacter » (#21) : l'écran raisonne sur la nature de l'échec, jamais sur une DioException.
    test('hors ligne : NetworkFailure', () async {
      adaptateur.couperReseau('POST', '/chat/conversations');

      await expectLater(depot.openConversation(prestataireId: 'u-presta-1'), throwsA(isA<NetworkFailure>()));
    });

    test('refus du serveur (403, sans jeton valide) : ForbiddenFailure', () async {
      adaptateur.repondre('POST', '/chat/conversations', statut: 403, corps: {'status': 403, 'message': 'Accès refusé'});

      await expectLater(depot.openConversation(prestataireId: 'u-presta-1'), throwsA(isA<ForbiddenFailure>()));
    });

    test('refus motivé (400) : ValidationFailure portant le message du serveur', () async {
      adaptateur.repondre('POST', '/chat/conversations',
          statut: 400, corps: {'status': 400, 'message': 'Paramètre invalide', 'timestamp': '2026-12-26T10:00:00'});

      await expectLater(
        depot.openConversation(prestataireId: 'pas-un-uuid'),
        throwsA(isA<ValidationFailure>().having((echec) => echec.motif, 'motif', 'Paramètre invalide')),
      );
    });

    test('erreur du serveur (500) : ServerFailure', () async {
      adaptateur.repondre('POST', '/chat/conversations', statut: 500, corps: {'status': 500, 'message': 'Erreur interne'});

      await expectLater(depot.openConversation(prestataireId: 'u-presta-1'), throwsA(isA<ServerFailure>()));
    });

    // Mesuré sur le vrai jar (main 2e83d8a, e2e de #21) : à la CRÉATION, le serveur renvoie `"createdAt": null`
    // (`@CreationTimestamp` n'est rempli qu'à l'écriture en base, après la construction de la réponse). Le premier
    // « Contacter » échouait donc, alors que la conversation était bien créée.
    test('conversation tout juste créée : date encore inconnue (createdAt null), la conversation est rendue', () async {
      adaptateur.repondre('POST', '/chat/conversations', corps: {..._conversationBackend('conv-1'), 'createdAt': null});

      final conversation = await depot.openConversation(prestataireId: 'u-presta-1');

      expect(conversation.id, 'conv-1');
      expect(conversation.prestataireNom, 'Awa Koné');
      expect(conversation.createdAt, isNull);
    });

    test('date de création absente de la réponse : inconnue, la conversation est rendue', () async {
      adaptateur.repondre('POST', '/chat/conversations', corps: Map.of(_conversationBackend('conv-1'))..remove('createdAt'));

      final conversation = await depot.openConversation(prestataireId: 'u-presta-1');

      expect(conversation.createdAt, isNull);
    });

    test('conversation retrouvée : sa date de création est lue', () async {
      adaptateur.repondre('POST', '/chat/conversations', corps: _conversationBackend('conv-1'));

      final conversation = await depot.openConversation(prestataireId: 'u-presta-1');

      expect(conversation.createdAt, DateTime(2026, 12, 24, 9));
    });

    test('date de création illisible (ni texte ni null) : erreur de format, jamais une date inventée', () async {
      adaptateur.repondre('POST', '/chat/conversations', corps: {..._conversationBackend('conv-1'), 'createdAt': 42});

      await expectLater(depot.openConversation(prestataireId: 'u-presta-1'), throwsA(isA<FormatException>()));
    });
  });

  group('getMessages', () {
    test('GET de l’historique paginé (50 par page) et décodage des messages', () async {
      adaptateur.repondre('GET', '/chat/conversations/conv-1/messages',
          corps: [_messageBackend('m1'), _messageBackend('m2', contenu: 'Ça marche')]);

      final messages = (await depot.getMessages('conv-1', page: 2)).donnees;

      expect(adaptateur.derniere('GET', '/chat/conversations/conv-1/messages').queryParameters,
          {'page': 2, 'size': 50});
      expect(messages.map((m) => m.contenu), ['Bonjour', 'Ça marche']);
      final premier = messages.first;
      expect(premier.auteurId, 'u-presta-1');
      expect(premier.auteurNom, 'Awa Koné');
      expect(premier.lu, isTrue);
      expect(premier.createdAt, DateTime(2026, 12, 25, 10, 30));
      expect(premier.isFrom('u-presta-1'), isTrue);
      expect(premier.isFrom('u-client-1'), isFalse);
    });

    test('message vocal : décodé avec le texte de repli fourni par le backend', () async {
      adaptateur.repondre('GET', '/chat/conversations/conv-1/messages', corps: [
        _messageBackend('m1',
            contenu: 'Message vocal (0:12)',
            type: 'AUDIO',
            audio: {
              'dureeMs': 12000,
              'format': 'M4A',
              'typeMime': 'audio/mp4',
              'url': '/api/v1/messages/audio/m1',
            }),
      ]);

      final messages = (await depot.getMessages('conv-1')).donnees;

      expect(messages.single.contenu, 'Message vocal (0:12)');
    });

    test('accès refusé (403) : ForbiddenFailure, jamais masqué par une copie', () async {
      adaptateur.repondre('GET', '/chat/conversations/conv-1/messages', corps: [_messageBackend('m1')]);
      await depot.getMessages('conv-1');
      adaptateur.repondre('GET', '/chat/conversations/conv-1/messages', statut: 403, corps: {'status': 403});

      await expectLater(depot.getMessages('conv-1'), throwsA(isA<ForbiddenFailure>()));
    });

    test('hors ligne : la copie de cette conversation (et de cette page) seulement', () async {
      adaptateur.repondre('GET', '/chat/conversations/conv-1/messages', corps: [_messageBackend('m1')]);
      await depot.getMessages('conv-1');
      adaptateur
        ..couperReseau('GET', '/chat/conversations/conv-1/messages')
        ..couperReseau('GET', '/chat/conversations/conv-2/messages');

      final lecture = await depot.getMessages('conv-1');

      expect(lecture.donnees.single.id, 'm1');
      expect(lecture.depuisLeCache, isTrue);
      await expectLater(depot.getMessages('conv-2'), throwsA(isA<NetworkFailure>()));
      await expectLater(depot.getMessages('conv-1', page: 1), throwsA(isA<NetworkFailure>()));
      expect(cache.entrees.keys, [ChatRepositoryImpl.cleMessages('conv-1', 0)]);
    });

    test('hors ligne : un message vocal de la copie garde son enregistrement (#13, #15)', () async {
      adaptateur.repondre('GET', '/chat/conversations/conv-1/messages', corps: [
        _messageBackend('m1'),
        _messageBackend('m2',
            contenu: 'Message vocal (0:12)',
            type: 'AUDIO',
            audio: {
              'dureeMs': 12340,
              'format': 'M4A',
              'typeMime': 'audio/mp4',
              'url': '/api/v1/messages/audio/m2',
            }),
      ]);
      await depot.getMessages('conv-1');
      adaptateur.couperReseau('GET', '/chat/conversations/conv-1/messages');

      final lecture = await depot.getMessages('conv-1');

      expect(lecture.depuisLeCache, isTrue);
      expect(lecture.donnees.first.estVocal, isFalse);
      final vocal = lecture.donnees.last;
      expect(vocal.contenu, 'Message vocal (0:12)');
      expect(
        vocal.audio,
        const AudioVocal(
          duree: Duration(milliseconds: 12340),
          typeMime: 'audio/mp4',
          chemin: '/api/v1/messages/audio/m2',
        ),
      );
    });
  });

  group('sendMessage : file d’envoi (#15)', () {
    test('dépose le message ; la file le poste (POST /chat/messages) et le livre', () async {
      adaptateur.repondre('POST', '/chat/messages', statut: 201, corps: _messageBackend('m5'));
      await relais.demarrer();
      final livres = <ChatMessage>[];
      depot.messagesLivres('conv-1').listen(livres.add);

      await depot.sendMessage(conversationId: 'conv-1', contenu: 'Bonjour');
      await _laisserFiler();

      expect(adaptateur.derniere('POST', '/chat/messages').data, {'conversationId': 'conv-1', 'contenu': 'Bonjour'});
      expect(livres.single.id, 'm5');
      expect(file.disque, isEmpty);
    });

    test('hors ligne : le message reste dans la file, à envoyer, réseau annoncé indisponible', () async {
      adaptateur.couperReseau('POST', '/chat/messages');
      await relais.demarrer();
      final etats = <EtatFileEnvois>[];
      depot.suivreEnvois('conv-1').listen(etats.add);

      await depot.sendMessage(conversationId: 'conv-1', contenu: 'Bonjour', dejaVus: {'m1'});
      await _laisserFiler();

      final envoi = etats.last.envois.single;
      expect(envoi.etat, EtatEnvoi.aEnvoyer);
      expect(envoi.contenu, 'Bonjour');
      expect(envoi.dejaVus, {'m1'});
      expect(etats.last.reseauIndisponible, isTrue);
      expect(file.enregistres.single.contenu, 'Bonjour');
    });

    test('abandonner, renvoyer et confirmer passent par la file', () async {
      adaptateur.repondre('POST', '/chat/messages', statut: 500, corps: {'status': 500});
      await relais.demarrer();
      await depot.sendMessage(conversationId: 'conv-1', contenu: 'un');
      await _laisserFiler();
      final id = file.enregistres.single.idLocal;
      expect(file.enregistres.single.etat, EtatEnvoi.nonConfirme);

      adaptateur.repondre('POST', '/chat/messages', statut: 201, corps: _messageBackend('m5'));
      await depot.renvoyer(id);
      await _laisserFiler();
      expect(file.disque, isEmpty);

      adaptateur.repondre('POST', '/chat/messages', statut: 500, corps: {'status': 500});
      await depot.sendMessage(conversationId: 'conv-1', contenu: 'deux');
      await _laisserFiler();
      await depot.confirmerEnvois({file.enregistres.single.idLocal});
      expect(file.disque, isEmpty);

      await depot.sendMessage(conversationId: 'conv-1', contenu: 'trois');
      await _laisserFiler();
      await depot.abandonnerEnvoi(file.enregistres.single.idLocal);
      expect(file.disque, isEmpty);
    });
  });

  group('temps réel', () {
    test('connectRealtime s’authentifie avec le jeton stocké et convertit les messages reçus', () async {
      final recus = <ChatMessage>[];

      depot.connectRealtime(conversationId: 'conv-1', onMessage: recus.add);
      await Future<void>.delayed(Duration.zero);
      datasource.pousser(_messageBackend('m7', contenu: 'Je suis en route'));

      expect(datasource.connexions, [(conversationId: 'conv-1', token: 'jeton-stocke')]);
      expect(recus.single.id, 'm7');
      expect(recus.single.contenu, 'Je suis en route');
    });

    test('disconnect coupe la connexion', () async {
      depot.connectRealtime(conversationId: 'conv-1', onMessage: (_) {});
      await Future<void>.delayed(Duration.zero);

      depot.disconnect();

      expect(datasource.nbDeconnexions, 1);
      expect(datasource.connecte, isFalse);
    });

    test(
      'disconnect juste après connectRealtime : aucune connexion ne reste ouverte',
      () async {
        depot.connectRealtime(conversationId: 'conv-1', onMessage: (_) {});
        depot.disconnect();
        await Future<void>.delayed(Duration.zero);

        expect(datasource.connecte, isFalse);
      },
      skip: 'Bug connu #26 : connectRealtime est `void … async` ; la connexion est '
          'ouverte après la lecture du jeton, donc après un disconnect précoce (fuite STOMP).',
    );
  });
}
