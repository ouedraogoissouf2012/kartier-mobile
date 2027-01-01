import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/hors_ligne/lecture.dart';
import 'package:kartier_mobile/features/chat/domain/entities/envoi_message.dart';
import 'package:kartier_mobile/features/chat/domain/entities/message_en_attente.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/chat_cubit.dart';

import '../../../helpers/erreurs_reseau.dart';
import '../../../helpers/etats_emis.dart';
import '../fakes/envois_exemples.dart';
import '../fakes/fake_chat_repository.dart';
import '../fakes/fakes_vocal.dart' show messageVocalDeTest;

/// Résumé lisible d'un état : identifiants des messages et drapeau d'envoi
/// (une chaîne, car l'égalité des records compare les listes par identité).
String _resume(ChatState etat) => switch (etat) {
      ChatLoaded(:final messages, :final sending) =>
        '${messages.map((m) => m.id).join(',')} | envoi:$sending',
      _ => '${etat.runtimeType}',
    };

class _Observateur extends BlocObserver {
  final List<Object> erreurs = [];

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    erreurs.add(error);
    super.onError(bloc, error, stackTrace);
  }
}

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

  Future<void> laisserFiler() async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('état initial : ChatInitial', () {
    expect(cubit.state, ChatInitial());
  });

  group('loadMessages', () {
    test('succès : ChatLoading puis ChatLoaded avec l’historique, puis abonnement temps réel', () async {
      final etats = await etatsEmisPendant(cubit, cubit.loadMessages);

      expect(etats, [ChatLoading(), ChatLoaded(messages: depot.historique)]);
      expect(depot.lecturesHistorique, ['conv-1']);
      expect(depot.abonnementsTempsReel, ['conv-1']);
    });

    test('historique venu de la copie locale (hors ligne) : sa provenance est dans l’état', () async {
      final copie = DuCache(enregistreLe: DateTime.utc(2026, 12, 25, 18), cause: CauseIndisponibilite.horsLigne);
      depot.provenanceHistorique = copie;

      await chargerPuisViderLaFile();

      expect((cubit.state as ChatLoaded).provenance, copie);
    });

    test('hors ligne sans copie : message qui l’explique, et aucun abonnement temps réel', () async {
      depot.erreurHistorique = const NetworkFailure();

      final etats = await etatsEmisPendant(cubit, cubit.loadMessages);

      expect(etats, [ChatLoading(), ChatError(ChatCubit.messageHorsLigne)]);
      expect(depot.abonnementsTempsReel, isEmpty);
    });

    test('autre échec : message générique', () async {
      depot.erreurHistorique = erreurHttp(500);

      final etats = await etatsEmisPendant(cubit, cubit.loadMessages);

      expect(etats, [ChatLoading(), ChatError(ChatCubit.messageEchec)]);
    });

    test('messages en attente déjà dans la file : affichés dès le premier état, à la suite', () async {
      depot.publierFile([envoiDeTest('a')]);

      final etats = await etatsEmisPendant(cubit, cubit.loadMessages);

      expect(etats.map(_resume), ['ChatLoading', 'm1,m2,local:a | envoi:false']);
    });

    test('page fermée pendant la lecture : rien n’est émis, sans erreur', () async {
      final lecture = cubit.loadMessages();
      await cubit.close();
      await lecture;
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

    test('un message reçu passe avant les messages en attente', () async {
      depot.publierFile([envoiDeTest('a')]);
      await chargerPuisViderLaFile();

      depot.recevoir(messageDeTest('m3'));
      await laisserFiler();

      expect(_resume(cubit.state), 'm1,m2,m3,local:a | envoi:false');
    });
  });

  group('sendMessage : dépôt dans la file d’envoi (#15)', () {
    test('dépose le texte nettoyé ; « envoi » levé pendant le dépôt seulement', () async {
      await chargerPuisViderLaFile();

      final etats = await etatsEmisPendant(cubit, () => cubit.sendMessage('  À demain  '));

      expect(depot.envois, [(conversationId: 'conv-1', contenu: 'À demain')]);
      expect(etats.map(_resume), ['m1,m2 | envoi:true', 'm1,m2 | envoi:false']);
    });

    test('mes messages de même texte déjà affichés sont transmis (rapprochement)', () async {
      depot.historique = [
        messageDeTest('m1', auteurId: 'u-client-1', contenu: 'Ok'),
        messageDeTest('m2', auteurId: 'u-presta-1', contenu: 'Ok'),
        messageDeTest('m3', auteurId: 'u-client-1', contenu: 'Autre'),
      ];
      await chargerPuisViderLaFile();

      await cubit.sendMessage('Ok');

      expect(depot.dejaVusDesDepots.single, {'m1'});
    });

    test('texte vide ou blanc : rien n’est déposé ni émis', () async {
      await chargerPuisViderLaFile();

      final etats = await etatsEmisPendant(cubit, () async {
        await cubit.sendMessage('');
        await cubit.sendMessage('   \n ');
      });

      expect(depot.envois, isEmpty);
      expect(etats, isEmpty);
    });

    test('conversation pas encore chargée : rien n’est déposé', () async {
      final etats = await etatsEmisPendant(cubit, () => cubit.sendMessage('Bonjour'));

      expect(depot.envois, isEmpty);
      expect(etats, isEmpty);
    });

    test('dépôt impossible : signalé à l’observateur, l’indicateur d’envoi retombe', () async {
      final observateur = _Observateur();
      final precedent = Bloc.observer;
      Bloc.observer = observateur;
      addTearDown(() => Bloc.observer = precedent);
      final cubitObserve = ChatCubit(repository: depot, conversationId: 'conv-1', currentUserId: 'u-client-1');
      addTearDown(cubitObserve.close);
      await cubitObserve.loadMessages();
      final panne = StateError('dépôt impossible');
      depot.erreurEnvoi = panne;

      await cubitObserve.sendMessage('Bonjour');

      expect(observateur.erreurs, [panne]);
      expect(_resume(cubitObserve.state), 'm1,m2 | envoi:false');
    });

    test('le message déposé s’affiche « en attente » dès que la file l’annonce', () async {
      await chargerPuisViderLaFile();
      await cubit.sendMessage('À demain');

      depot.publierFile([envoiDeTest('a', contenu: 'À demain')]);
      await laisserFiler();

      final dernier = (cubit.state as ChatLoaded).messages.last as MessageEnAttente;
      expect(dernier.contenu, 'À demain');
      expect(dernier.isFrom('u-client-1'), isTrue);
      expect(dernier.envoi.etat, EtatEnvoi.aEnvoyer);
    });

    test('réseau indisponible annoncé par la file : le message « attend le réseau »', () async {
      await chargerPuisViderLaFile();

      depot.publierFile([envoiDeTest('a')], reseauIndisponible: true);
      await laisserFiler();

      expect(((cubit.state as ChatLoaded).messages.last as MessageEnAttente).attendLeReseau, isTrue);
    });

    test('livré : le message du serveur remplace l’envoi, sans doublon (livraison puis sortie de la file)',
        () async {
      depot.publierFile([envoiDeTest('a', etat: EtatEnvoi.enCours, contenu: 'À demain')]);
      await chargerPuisViderLaFile();
      expect(_resume(cubit.state), 'm1,m2,local:a | envoi:false');

      depot.livrer(messageDeTest('m9', auteurId: 'u-client-1', contenu: 'À demain'));
      await laisserFiler();
      expect(_resume(cubit.state), 'm1,m2,m9 | envoi:false', reason: 'envoi en vol rapproché du message livré');

      depot.publierFile(const []);
      await laisserFiler();
      expect(_resume(cubit.state), 'm1,m2,m9 | envoi:false');
    });

    test('écho temps réel avant la réponse de l’envoi : aucun doublon', () async {
      depot.publierFile([envoiDeTest('a', etat: EtatEnvoi.enCours, contenu: 'À demain')]);
      await chargerPuisViderLaFile();

      depot.recevoir(messageDeTest('m9', auteurId: 'u-client-1', contenu: 'À demain'));
      depot.livrer(messageDeTest('m9', auteurId: 'u-client-1', contenu: 'À demain'));
      depot.publierFile(const []);
      await laisserFiler();

      expect(_resume(cubit.state), 'm1,m2,m9 | envoi:false');
    });

    test('message d’un tiers reçu pendant l’envoi : il est conservé (#26, chemin de la file)', () async {
      await chargerPuisViderLaFile();
      depot.envoiRetenu = Completer<void>();

      final envoi = cubit.sendMessage('Bonjour');
      await Future<void>.delayed(Duration.zero);
      depot.recevoir(messageDeTest('m-tiers', contenu: 'Message pendant l’envoi'));
      depot.envoiRetenu!.complete();
      await envoi;
      depot.livrer(messageDeTest('m-envoye', auteurId: 'u-client-1'));
      await laisserFiler();

      final etat = cubit.state as ChatLoaded;
      expect(etat.messages.map((m) => m.id), ['m1', 'm2', 'm-tiers', 'm-envoye']);
    });
  });

  group('envoi non confirmé', () {
    test('confirmé par un message de la conversation (même texte, nouveau) : la file est prévenue', () async {
      depot.publierFile([envoiDeTest('a', etat: EtatEnvoi.nonConfirme, contenu: 'Ok')]);
      depot.historique = [...depot.historique, messageDeTest('m9', auteurId: 'u-client-1', contenu: 'Ok')];

      await chargerPuisViderLaFile();

      expect(_resume(cubit.state), 'm1,m2,m9 | envoi:false');
      expect(depot.confirmations, [
        {'a'}
      ]);
    });

    test('pas de livraison visible : reste affiché, et la file n’est pas prévenue', () async {
      depot.publierFile([envoiDeTest('a', etat: EtatEnvoi.nonConfirme, contenu: 'Ok')]);

      await chargerPuisViderLaFile();

      expect(_resume(cubit.state), 'm1,m2,local:a | envoi:false');
      expect(depot.confirmations, isEmpty);
    });

    test('renvoyer et supprimer passent par le dépôt', () async {
      await chargerPuisViderLaFile();

      await cubit.renvoyer('a');
      await cubit.supprimerEnvoi('b');

      expect(depot.renvois, ['a']);
      expect(depot.abandons, ['b']);
    });
  });

  group('actualiser', () {
    test('relit l’historique sans repasser par le chargement ; garde les messages reçus entre-temps', () async {
      depot.provenanceHistorique =
          DuCache(enregistreLe: DateTime.utc(2026, 12, 25), cause: CauseIndisponibilite.horsLigne);
      await chargerPuisViderLaFile();
      depot.recevoir(messageDeTest('m3'));
      depot
        ..historique = [messageDeTest('m1'), messageDeTest('m2', auteurId: 'u-client-1'), messageDeTest('m4')]
        ..provenanceHistorique = const DuServeur();

      final etats = await etatsEmisPendant(cubit, cubit.actualiser);

      expect(etats.whereType<ChatLoading>(), isEmpty);
      expect(_resume(cubit.state), 'm1,m2,m4,m3 | envoi:false');
      expect((cubit.state as ChatLoaded).provenance, const DuServeur());
    });

    test('toujours hors ligne : l’affichage reste tel quel', () async {
      await chargerPuisViderLaFile();
      depot.erreurHistorique = const NetworkFailure();

      final etats = await etatsEmisPendant(cubit, cubit.actualiser);

      expect(etats, isEmpty);
    });

    test('avant le premier chargement : charge normalement', () async {
      final etats = await etatsEmisPendant(cubit, cubit.actualiser);

      expect(etats.first, ChatLoading());
    });
  });

  test('close() coupe la connexion temps réel et le suivi de la file', () async {
    await chargerPuisViderLaFile();

    await cubit.close();
    await laisserFiler();

    expect(depot.nbDeconnexions, 1);
    expect(depot.abonne, isFalse);
    expect(depot.fileSuivie, isFalse);
  });

  test('après close(), un événement de la file ou une livraison est ignoré sans erreur', () async {
    await chargerPuisViderLaFile();
    final livraison = depot.messagesLivres('conv-1').listen((_) {});
    addTearDown(livraison.cancel);
    await cubit.close();

    depot.livrer(messageDeTest('m9'));
    await laisserFiler();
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

  // Messages vocaux (#13) et file d'envoi hors ligne (#15) ensemble.
  group('message vocal pendant qu’un texte attend dans la file', () {
    test('vocal reçu en temps réel : affiché avant le texte, qui reste en attente', () async {
      depot.publierFile([envoiDeTest('a', contenu: 'À demain')]);
      await chargerPuisViderLaFile();

      depot.recevoir(messageVocalDeTest('m-vocal'));
      await laisserFiler();

      expect(_resume(cubit.state), 'm1,m2,m-vocal,local:a | envoi:false');
      final messages = (cubit.state as ChatLoaded).messages;
      expect(messages[2].estVocal, isTrue);
      expect((messages[3] as MessageEnAttente).contenu, 'À demain');
    });

    test('mon vocal au texte de repli identique à un texte non confirmé : le texte n’est pas confirmé', () async {
      depot.publierFile([envoiDeTest('a', etat: EtatEnvoi.nonConfirme, contenu: 'Message vocal (0:12)')]);
      await chargerPuisViderLaFile();

      cubit.ajouterMessage(messageVocalDeTest('m-vocal', auteurId: 'u-client-1'));
      await laisserFiler();

      expect(_resume(cubit.state), 'm1,m2,m-vocal,local:a | envoi:false');
      expect(depot.confirmations, isEmpty, reason: 'la file oublierait un texte jamais arrivé');
    });
  });
}
