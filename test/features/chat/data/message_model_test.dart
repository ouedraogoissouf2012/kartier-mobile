import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/chat/data/models/message_model.dart';
import 'package:kartier_mobile/features/chat/domain/entities/audio_vocal.dart';

import '../fakes/reponses_backend_chat.dart';

void main() {
  group('message texte', () {
    test('type TEXT, audio null : texte, sans enregistrement', () {
      final message = MessageModel.fromJson(messageTexteBackend('m1', contenu: 'Bonjour')).toDomain();

      expect(message.contenu, 'Bonjour');
      expect(message.audio, isNull);
      expect(message.estVocal, isFalse);
    });

    test('réponse d’un serveur antérieur aux messages vocaux (ni type ni audio) : texte', () {
      final json = messageTexteBackend('m1', contenu: 'Bonjour')
        ..remove('type')
        ..remove('audio');

      final message = MessageModel.fromJson(json).toDomain();

      expect(message.contenu, 'Bonjour');
      expect(message.estVocal, isFalse);
    });
  });

  group('message vocal', () {
    test('type AUDIO : durée, type réel et chemin d’écoute fournis par le serveur', () {
      final message = MessageModel.fromJson(messageVocalBackend('m1', dureeMs: 12340, format: 'OGG')).toDomain();

      expect(message.estVocal, isTrue);
      expect(
        message.audio,
        const AudioVocal(
          duree: Duration(milliseconds: 12340),
          typeMime: 'audio/ogg',
          chemin: '/api/v1/messages/audio/m1',
        ),
      );
      // Le texte de repli du serveur reste disponible (liste des conversations, lecteurs d'écran).
      expect(message.contenu, 'Message vocal (0:12)');
    });

    for (final (format, typeMime) in [('M4A', 'audio/mp4'), ('OGG', 'audio/ogg'), ('MP3', 'audio/mpeg')]) {
      test('format $format : type $typeMime repris tel quel', () {
        final message = MessageModel.fromJson(messageVocalBackend('m1', format: format)).toDomain();

        expect(message.audio!.typeMime, typeMime);
      });
    }

    // Toute incohérence dans la partie « audio » ramène au texte de repli que le serveur prévoit pour
    // les clients qui ne connaissent pas les messages vocaux : l'historique reste lisible.
    final malformes = <String, void Function(Map<String, dynamic> json)>{
      'audio absent': (json) => json['audio'] = null,
      'audio qui n’est pas un objet': (json) => json['audio'] = 'audio',
      'durée absente': (json) => (json['audio'] as Map).remove('dureeMs'),
      'durée non entière': (json) => (json['audio'] as Map)['dureeMs'] = 12.5,
      'durée nulle': (json) => (json['audio'] as Map)['dureeMs'] = 0,
      'durée négative': (json) => (json['audio'] as Map)['dureeMs'] = -5,
      'type MIME absent': (json) => (json['audio'] as Map).remove('typeMime'),
      'type MIME vide': (json) => (json['audio'] as Map)['typeMime'] = '  ',
      'chemin absent': (json) => (json['audio'] as Map).remove('url'),
      'chemin absolu vers un autre hôte': (json) =>
          (json['audio'] as Map)['url'] = 'https://ailleurs.example/api/v1/messages/audio/m1',
      'chemin sans hôte mais de schéma relatif (//hote)': (json) =>
          (json['audio'] as Map)['url'] = '//ailleurs.example/api/v1/messages/audio/m1',
      'chemin relatif sans barre initiale': (json) => (json['audio'] as Map)['url'] = 'api/v1/messages/audio/m1',
    };
    for (final MapEntry(key: cas, value: alterer) in malformes.entries) {
      test('$cas : message traité comme un texte (repli du serveur)', () {
        final json = messageVocalBackend('m1');
        alterer(json);

        final message = MessageModel.fromJson(json).toDomain();

        expect(message.estVocal, isFalse);
        expect(message.contenu, 'Message vocal (0:12)');
      });
    }

    test('type inconnu (évolution future du serveur) : texte de repli', () {
      final json = messageVocalBackend('m1')..['type'] = 'IMAGE';

      final message = MessageModel.fromJson(json).toDomain();

      expect(message.estVocal, isFalse);
      expect(message.contenu, 'Message vocal (0:12)');
    });

    test('partie audio présente sur un message TEXT : ignorée', () {
      final json = messageVocalBackend('m1')..['type'] = 'TEXT';

      expect(MessageModel.fromJson(json).toDomain().estVocal, isFalse);
    });
  });

  group('depuisCorps (réponse d’un envoi)', () {
    test('objet complet : décodé', () {
      final modele = MessageModel.depuisCorps(messageVocalBackend('m1'));

      expect(modele.toDomain().id, 'm1');
    });

    test('corps qui n’est pas un objet : FormatException', () {
      expect(() => MessageModel.depuisCorps(['m1']), throwsFormatException);
      expect(() => MessageModel.depuisCorps(null), throwsFormatException);
    });

    for (final champ in ['id', 'conversationId', 'auteurId', 'contenu']) {
      test('$champ absent : FormatException qui le nomme', () {
        final json = messageVocalBackend('m1')..remove(champ);

        expect(
          () => MessageModel.depuisCorps(json),
          throwsA(isA<FormatException>().having((e) => e.message, 'message', contains(champ))),
        );
      });
    }
  });
}
