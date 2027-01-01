import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/chat/domain/entities/audio_vocal.dart';
import 'package:kartier_mobile/features/chat/domain/entities/envoi_message.dart';
import 'package:kartier_mobile/features/chat/domain/entities/message.dart';
import 'package:kartier_mobile/features/chat/domain/entities/message_en_attente.dart';
import 'package:kartier_mobile/features/chat/domain/services/fusion_conversation.dart';

import '../fakes/envois_exemples.dart';

const _moi = 'u-client-1';

ChatMessage _serveur(String id, {String auteurId = _moi, String contenu = 'Bonjour'}) => ChatMessage(
      id: id,
      conversationId: 'conv-1',
      auteurId: auteurId,
      auteurNom: 'Yao',
      contenu: contenu,
      lu: false,
      createdAt: DateTime(2026, 12, 26, 10),
    );

/// « id » pour un message du serveur, « local:<idLocal> » pour un envoi en attente.
List<String> _ids(ConversationFusionnee f) => [for (final m in f.messages) m.id];

void main() {
  ConversationFusionnee fusion(List<ChatMessage> serveur, List<EnvoiMessage> envois) =>
      fusionnerConversation(serveur: serveur, envois: envois, moi: _moi);

  test('sans envoi : les messages du serveur, dans leur ordre', () {
    final f = fusion([_serveur('m1'), _serveur('m2', auteurId: 'u-presta-1')], const []);

    expect(_ids(f), ['m1', 'm2']);
    expect(f.confirmes, isEmpty);
  });

  test('envois en attente : à la suite du serveur, dans l’ordre de dépôt (pas celui de la liste reçue)', () {
    final f = fusion([_serveur('m1')], [envoiDeTest('b', ordre: 2), envoiDeTest('a', ordre: 1)]);

    expect(_ids(f), ['m1', 'local:a', 'local:b']);
    final enAttente = f.messages.whereType<MessageEnAttente>().first;
    expect(enAttente.auteurId, _moi);
    expect(enAttente.isFrom(_moi), isTrue);
    expect(enAttente.contenu, 'Bonjour');
  });

  test('les éléments « en attente » déjà présents dans la liste du serveur sont ignorés (pas de doublon)', () {
    final ancien = MessageEnAttente(envoiDeTest('a'), auteurId: _moi);

    final f = fusion([_serveur('m1'), ancien], [envoiDeTest('a')]);

    expect(_ids(f), ['m1', 'local:a']);
  });

  group('rapprochement d’un envoi parti au sort inconnu', () {
    for (final etat in [EtatEnvoi.enCours, EtatEnvoi.nonConfirme]) {
      test('$etat + message de moi, même texte, nouveau : livré, plus affiché en attente', () {
        final f = fusion([_serveur('m1'), _serveur('m9')], [envoiDeTest('a', etat: etat, dejaVus: {'m1'})]);

        expect(_ids(f), ['m1', 'm9']);
      });
    }

    test('nonConfirme livré : confirmé (la file l’oublie)', () {
      final f = fusion([_serveur('m9')], [envoiDeTest('a', etat: EtatEnvoi.nonConfirme)]);

      expect(f.confirmes, {'a'});
    });

    test('enCours livré : masqué mais pas confirmé (la réponse de la requête tranchera)', () {
      final f = fusion([_serveur('m9')], [envoiDeTest('a', etat: EtatEnvoi.enCours)]);

      expect(_ids(f), ['m9']);
      expect(f.confirmes, isEmpty);
    });

    test('message déjà présent au dépôt (dejaVus) : pas une livraison', () {
      final f = fusion([_serveur('m1')], [envoiDeTest('a', etat: EtatEnvoi.nonConfirme, dejaVus: {'m1'})]);

      expect(_ids(f), ['m1', 'local:a']);
      expect(f.confirmes, isEmpty);
    });

    test('texte différent : pas une livraison', () {
      final f = fusion([_serveur('m9', contenu: 'Bonsoir')], [envoiDeTest('a', etat: EtatEnvoi.nonConfirme)]);

      expect(f.confirmes, isEmpty);
      expect(_ids(f), ['m9', 'local:a']);
    });

    test('même texte mais d’un autre auteur : pas une livraison', () {
      final f = fusion([_serveur('m9', auteurId: 'u-presta-1')], [envoiDeTest('a', etat: EtatEnvoi.nonConfirme)]);

      expect(f.confirmes, isEmpty);
    });

    test('un message du serveur ne livre qu’un seul envoi, le plus ancien', () {
      final f = fusion([_serveur('m9')], [
        envoiDeTest('b', ordre: 2, etat: EtatEnvoi.nonConfirme),
        envoiDeTest('a', ordre: 1, etat: EtatEnvoi.nonConfirme),
      ]);

      expect(f.confirmes, {'a'});
      expect(_ids(f), ['m9', 'local:b']);
    });

    test('deux messages identiques du serveur livrent deux envois identiques', () {
      final f = fusion([_serveur('m8'), _serveur('m9')], [
        envoiDeTest('a', ordre: 1, etat: EtatEnvoi.nonConfirme),
        envoiDeTest('b', ordre: 2, etat: EtatEnvoi.nonConfirme),
      ]);

      expect(f.confirmes, {'a', 'b'});
      expect(_ids(f), ['m8', 'm9']);
    });

    for (final etat in [EtatEnvoi.aEnvoyer, EtatEnvoi.refuse]) {
      test('$etat : jamais rapproché (pas parti, ou renvoi choisi par l’utilisateur)', () {
        final f = fusion([_serveur('m9')], [envoiDeTest('a', etat: etat)]);

        expect(_ids(f), ['m9', 'local:a']);
        expect(f.confirmes, isEmpty);
      });
    }

    test('un « en attente » de la liste ne peut pas servir de livraison', () {
      final autre = MessageEnAttente(envoiDeTest('z'), auteurId: _moi);

      final f = fusion([autre], [envoiDeTest('a', etat: EtatEnvoi.nonConfirme)]);

      expect(f.confirmes, isEmpty);
    });

    // Un message vocal (#13) porte dans `contenu` le texte de repli du serveur (« Message vocal (0:12) ») ;
    // il ne part jamais par la file, qui n'envoie que du texte : il ne livre donc aucun envoi, même si
    // l'utilisateur a écrit ce texte-là mot pour mot. Sinon la file oublierait un texte jamais arrivé.
    for (final etat in [EtatEnvoi.enCours, EtatEnvoi.nonConfirme]) {
      test('$etat + mon message VOCAL au texte de repli identique : pas une livraison', () {
        const repli = 'Message vocal (0:12)';
        final vocal = ChatMessage(
          id: 'm9',
          conversationId: 'conv-1',
          auteurId: _moi,
          auteurNom: 'Yao',
          contenu: repli,
          lu: false,
          createdAt: DateTime(2026, 12, 26, 10),
          audio: const AudioVocal(
            duree: Duration(seconds: 12),
            typeMime: 'audio/mp4',
            chemin: '/api/v1/messages/audio/m9',
          ),
        );

        final f = fusion([vocal], [envoiDeTest('a', etat: etat, contenu: repli)]);

        expect(_ids(f), ['m9', 'local:a']);
        expect(f.confirmes, isEmpty);
      });
    }
  });

  test('réseau indisponible : seuls les envois à faire sont « en attente du réseau »', () {
    final f = fusionnerConversation(
      serveur: const [],
      envois: [
        envoiDeTest('a', ordre: 1),
        envoiDeTest('b', ordre: 2, etat: EtatEnvoi.nonConfirme, contenu: 'x'),
        envoiDeTest('c', ordre: 3, etat: EtatEnvoi.refuse),
      ],
      moi: _moi,
      reseauIndisponible: true,
    );

    expect([for (final m in f.messages.cast<MessageEnAttente>()) m.attendLeReseau], [true, false, false]);
  });

  test('réseau disponible : aucun envoi « en attente du réseau »', () {
    final f = fusion(const [], [envoiDeTest('a')]);

    expect((f.messages.single as MessageEnAttente).attendLeReseau, isFalse);
  });

  test('MessageEnAttente : identifiant préfixé, daté du dépôt en heure locale, égalité par valeur', () {
    final envoi = envoiDeTest('a');

    final message = MessageEnAttente(envoi, auteurId: _moi);

    expect(message.id, 'local:a');
    expect(message.createdAt, envoi.creeLe.toLocal());
    expect(message, MessageEnAttente(envoiDeTest('a'), auteurId: _moi));
    expect(message, isNot(MessageEnAttente(envoiDeTest('a', etat: EtatEnvoi.nonConfirme), auteurId: _moi)));
    expect(message.hashCode, MessageEnAttente(envoiDeTest('a'), auteurId: _moi).hashCode);
  });
}
