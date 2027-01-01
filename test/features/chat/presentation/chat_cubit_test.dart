import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/chat_cubit.dart';

import '../../../helpers/erreurs_reseau.dart';
import '../../../helpers/etats_emis.dart';
import '../fakes/fake_chat_repository.dart';
import '../fakes/fakes_vocal.dart' show messageVocalDeTest;

/// Résumé lisible d'un état : identifiants des messages et drapeau d'envoi
/// (une chaîne, car l'égalité des records compare les listes par identité).
String _resume(ChatState etat) => switch (etat) {
      ChatLoaded(:final messages, :final sending) =>
        '${messages.map((m) => m.id).join(',')} | envoi:$sending',
      _ => '${etat.runtimeType}',
    };

void main() {
  late FakeChatRepository depot;
  late ChatCubit cubit;

  setUp(() {
    depot = FakeChatRepository()
      ..historique = [messageDeTest('m1'), messageDeTest('m2', auteurId: 'u-client-1')];
    cubit = ChatCubit(repository: depot, conversationId: 'conv-1', currentUserId: 'u-client-1');
  });

  tearDown(() => cubit.close());

  Future<void> chargerPuisViderLaFile() async {
    await cubit.loadMessages();
    await Future<void>.delayed(Duration.zero);
  }

  test('état initial : ChatInitial', () {
    expect(cubit.state, ChatInitial());
  });

  group('loadMessages', () {
    test('succès : ChatLoading puis ChatLoaded avec l’historique, puis abonnement temps réel',
        () async {
      final etats = await etatsEmisPendant(cubit, cubit.loadMessages);

      expect(etats, [ChatLoading(), ChatLoaded(messages: depot.historique)]);
      expect(depot.lecturesHistorique, ['conv-1']);
      expect(depot.abonnementsTempsReel, ['conv-1']);
    });

    test('échec : ChatError et aucun abonnement temps réel', () async {
      depot.erreurHistorique = erreurHorsLigne();

      final etats = await etatsEmisPendant(cubit, cubit.loadMessages);

      expect(etats, [ChatLoading(), ChatError('Impossible de charger les messages')]);
      expect(depot.abonnementsTempsReel, isEmpty);
    });
  });

  group('temps réel', () {
    test('un message reçu est ajouté à la fin de la conversation', () async {
      await chargerPuisViderLaFile();

      final etats = await etatsEmisPendant(cubit, () async {
        depot.recevoir(messageDeTest('m3', contenu: 'Je passe demain'));
      });

      expect(etats.map(_resume), [
        'm1,m2,m3 | envoi:false',
      ]);
    });

    test('un message déjà présent (même identifiant) est ignoré', () async {
      await chargerPuisViderLaFile();

      final etats = await etatsEmisPendant(cubit, () async => depot.recevoir(messageDeTest('m2')));

      expect(etats, isEmpty);
      expect(_resume(cubit.state), 'm1,m2 | envoi:false');
    });
  });

  group('sendMessage', () {
    test('envoie le texte nettoyé : envoi en cours, puis message ajouté', () async {
      await chargerPuisViderLaFile();

      final etats = await etatsEmisPendant(cubit, () => cubit.sendMessage('  À demain  '));

      expect(depot.envois, [(conversationId: 'conv-1', contenu: 'À demain')]);
      expect(etats.map(_resume), [
        'm1,m2 | envoi:true',
        'm1,m2,m-envoye | envoi:false',
      ]);
    });

    test('texte vide ou blanc : rien n’est envoyé ni émis', () async {
      await chargerPuisViderLaFile();

      final etats = await etatsEmisPendant(cubit, () async {
        await cubit.sendMessage('');
        await cubit.sendMessage('   \n ');
      });

      expect(depot.envois, isEmpty);
      expect(etats, isEmpty);
    });

    test('conversation pas encore chargée : rien n’est envoyé', () async {
      final etats = await etatsEmisPendant(cubit, () => cubit.sendMessage('Bonjour'));

      expect(depot.envois, isEmpty);
      expect(etats, isEmpty);
    });

    test('échec de l’envoi : l’indicateur d’envoi retombe et la liste est inchangée', () async {
      await chargerPuisViderLaFile();
      depot.erreurEnvoi = erreurHttp(500, chemin: '/chat/messages');

      final etats = await etatsEmisPendant(cubit, () => cubit.sendMessage('Bonjour'));

      expect(etats.map(_resume), [
        'm1,m2 | envoi:true',
        'm1,m2 | envoi:false',
      ]);
    });

    test('écho WebSocket du message reçu avant la réponse REST : aucun doublon', () async {
      await chargerPuisViderLaFile();
      depot.envoiRetenu = Completer<void>();

      final envoi = cubit.sendMessage('Bonjour');
      await Future<void>.delayed(Duration.zero);
      depot.recevoir(messageDeTest('m-envoye', auteurId: 'u-client-1'));
      depot.envoiRetenu!.complete();
      await envoi;

      expect(_resume(cubit.state), 'm1,m2,m-envoye | envoi:false');
    });

    test('écho WebSocket reçu après la réponse REST : ignoré', () async {
      await chargerPuisViderLaFile();
      await cubit.sendMessage('Bonjour');

      depot.recevoir(messageDeTest('m-envoye', auteurId: 'u-client-1'));
      await Future<void>.delayed(Duration.zero);

      expect(_resume(cubit.state), 'm1,m2,m-envoye | envoi:false');
    });

    test(
      'message d’un tiers reçu pendant l’envoi : il est conservé',
      () async {
        await chargerPuisViderLaFile();
        depot.envoiRetenu = Completer<void>();

        final envoi = cubit.sendMessage('Bonjour');
        await Future<void>.delayed(Duration.zero);
        depot.recevoir(messageDeTest('m-tiers', contenu: 'Message pendant l’envoi'));
        depot.envoiRetenu!.complete();
        await envoi;

        final etat = cubit.state as ChatLoaded;
        expect(etat.messages.map((m) => m.id),
            containsAll(<String>['m1', 'm2', 'm-tiers', 'm-envoye']));
      },
      skip: 'Bug connu #26 : sendMessage repart de l’état capturé avant l’await et '
          'écrase les messages reçus entre-temps.',
    );
  });

  group('ajouterMessage (message vocal envoyé, #13)', () {
    test('ajouté à la fin de la conversation', () async {
      await chargerPuisViderLaFile();

      final etats = await etatsEmisPendant(cubit, () async => cubit.ajouterMessage(messageVocalDeTest('m-vocal')));

      expect(etats.map(_resume), ['m1,m2,m-vocal | envoi:false']);
      expect((cubit.state as ChatLoaded).messages.last.estVocal, isTrue);
    });

    test('écho temps réel arrivé avant la réponse de l’envoi : aucun doublon', () async {
      await chargerPuisViderLaFile();
      depot.recevoir(messageVocalDeTest('m-vocal', auteurId: 'u-client-1'));
      await Future<void>.delayed(Duration.zero);

      final etats = await etatsEmisPendant(cubit, () async => cubit.ajouterMessage(messageVocalDeTest('m-vocal')));

      expect(etats, isEmpty);
      expect(_resume(cubit.state), 'm1,m2,m-vocal | envoi:false');
    });

    test('écho temps réel arrivé après : ignoré', () async {
      await chargerPuisViderLaFile();
      cubit.ajouterMessage(messageVocalDeTest('m-vocal'));

      depot.recevoir(messageVocalDeTest('m-vocal', auteurId: 'u-client-1'));
      await Future<void>.delayed(Duration.zero);

      expect(_resume(cubit.state), 'm1,m2,m-vocal | envoi:false');
    });

    test('part de l’état courant : un message reçu juste avant est conservé', () async {
      await chargerPuisViderLaFile();
      depot.recevoir(messageDeTest('m3'));
      await Future<void>.delayed(Duration.zero);

      cubit.ajouterMessage(messageVocalDeTest('m-vocal'));

      expect(_resume(cubit.state), 'm1,m2,m3,m-vocal | envoi:false');
    });

    test('conversation pas encore chargée : ignoré', () async {
      final etats = await etatsEmisPendant(cubit, () async => cubit.ajouterMessage(messageVocalDeTest('m-vocal')));

      expect(etats, isEmpty);
    });

    test('page fermée : ignoré, sans erreur', () async {
      await chargerPuisViderLaFile();
      await cubit.close();

      cubit.ajouterMessage(messageVocalDeTest('m-vocal'));
    });
  });

  test('close() coupe la connexion temps réel', () async {
    await chargerPuisViderLaFile();

    await cubit.close();

    expect(depot.nbDeconnexions, 1);
    expect(depot.abonne, isFalse);
  });
}
