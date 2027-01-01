import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/echec_envoi.dart';
import 'package:kartier_mobile/features/chat/data/datasources/chat_remote_datasource.dart';
import 'package:kartier_mobile/features/chat/data/services/expediteur_messages_http.dart';

import '../../../helpers/fake_http_client_adapter.dart';

// Pile réelle : vrai Dio, vraie datasource ; seul le transport est simulé.

/// `MessageResponse` du backend (main 2e83d8a) pour un message texte.
Map<String, Object?> _messageCree() => {
      'id': 'm-42',
      'conversationId': 'conv-1',
      'auteurId': 'u-client-1',
      'auteurNom': 'Yao Kouassi',
      'contenu': 'Je passe demain',
      'lu': false,
      'createdAt': '2026-12-26T10:15:30.123456',
      'type': 'TEXT',
      'audio': null,
    };

void main() {
  late FakeHttpClientAdapter adaptateur;
  late ExpediteurMessagesHttp expediteur;

  setUp(() {
    adaptateur = FakeHttpClientAdapter();
    expediteur = ExpediteurMessagesHttp(ChatRemoteDatasource(dioDeTest(adaptateur), configuration: configurationDeTest));
  });

  Future<Object?> envoyer() => expediteur.envoyer(conversationId: 'conv-1', contenu: 'Je passe demain');

  test('201 : le message tel que le serveur l’a enregistré ; corps de requête exact', () async {
    adaptateur.repondre('POST', '/chat/messages', statut: 201, corps: _messageCree());

    final message = await expediteur.envoyer(conversationId: 'conv-1', contenu: 'Je passe demain');

    expect(message.id, 'm-42');
    expect(message.contenu, 'Je passe demain');
    final requete = adaptateur.derniere('POST', '/chat/messages');
    expect(jsonDecode(utf8.decode(adaptateur.corpsDe(requete))),
        {'conversationId': 'conv-1', 'contenu': 'Je passe demain'});
  });

  test('pas de réseau : EnvoiNonParvenu (renvoyable sans doublon)', () async {
    adaptateur.couperReseau('POST', '/chat/messages');

    await expectLater(envoyer(), throwsA(const EnvoiNonParvenu()));
  });

  test('500 : EnvoiIncertain', () async {
    adaptateur.repondre('POST', '/chat/messages', statut: 500, corps: {'status': 500, 'message': 'Erreur interne'});

    await expectLater(envoyer(), throwsA(const EnvoiIncertain()));
  });

  test('403 (pas participant) : EnvoiRefuse avec le motif du serveur', () async {
    adaptateur.repondre('POST', '/chat/messages', statut: 403, corps: {
      'status': 403,
      'code': 'ACCES_REFUSE',
      'message': 'Accès refusé à cette conversation',
    });

    await expectLater(envoyer(), throwsA(const EnvoiRefuse(statut: 403, motif: 'Accès refusé à cette conversation')));
  });

  test('401 : EnvoiSessionRefusee', () async {
    adaptateur.repondre('POST', '/chat/messages', statut: 401, corps: {'status': 401, 'message': 'Non authentifié'});

    await expectLater(envoyer(), throwsA(const EnvoiSessionRefusee()));
  });

  test('201 au corps illisible (champ manquant) : EnvoiIncertain, le serveur l’a créé', () async {
    adaptateur.repondre('POST', '/chat/messages', statut: 201, corps: {'id': 'm-42'});

    await expectLater(envoyer(), throwsA(const EnvoiIncertain()));
  });

  test('201 à la date illisible : EnvoiIncertain', () async {
    adaptateur.repondre('POST', '/chat/messages', statut: 201, corps: {..._messageCree(), 'createdAt': 'hier'});

    await expectLater(envoyer(), throwsA(const EnvoiIncertain()));
  });
}
