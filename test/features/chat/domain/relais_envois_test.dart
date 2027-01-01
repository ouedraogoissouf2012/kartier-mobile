import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/echec_envoi.dart';
import 'package:kartier_mobile/features/chat/domain/entities/envoi_message.dart';
import 'package:kartier_mobile/features/chat/domain/entities/etat_file_envois.dart';
import 'package:kartier_mobile/features/chat/domain/entities/message.dart';
import 'package:kartier_mobile/features/chat/domain/services/relais_envois.dart';

import '../fakes/envois_exemples.dart';
import '../fakes/fakes_file_envois.dart';

/// Laisse s'exécuter les traitements asynchrones en mémoire (aucune vraie attente).
Future<void> _laisserFiler() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// « idLocal:état » de chaque envoi d'un état de file, + « réseau KO » si annoncé.
String _resume(EtatFileEnvois etat) => [
      for (final e in etat.envois) '${e.idLocal}:${e.etat.name}',
      if (etat.reseauIndisponible) 'réseau KO',
    ].join(' ');

void main() {
  late FileEnvoisMemoire file;
  late ExpediteurProgramme expediteur;
  late PlanificateurManuel planificateur;
  late StreamController<void> reprises;
  late RelaisEnvois relais;
  late int identifiants;

  RelaisEnvois nouveauRelais() => RelaisEnvois(
        file: file,
        expediteur: expediteur,
        planificateur: planificateur,
        reprises: () => reprises.stream,
        maintenant: () => DateTime.utc(2026, 12, 26, 9, 30),
        nouvelIdentifiant: () => 'e${++identifiants}',
      );

  setUp(() {
    file = FileEnvoisMemoire();
    expediteur = ExpediteurProgramme();
    planificateur = PlanificateurManuel();
    reprises = StreamController<void>.broadcast();
    identifiants = 0;
    relais = nouveauRelais();
  });

  tearDown(() => relais.arreter());

  /// Suit la file de conv-1 : chaque état annoncé, résumé.
  List<String> suivreConv1() {
    final etats = <String>[];
    relais.suivre('conv-1').listen((e) => etats.add(_resume(e)));
    return etats;
  }

  Future<void> demarrerEtDeposer(List<String> textes, {String conversationId = 'conv-1'}) async {
    await relais.demarrer();
    for (final texte in textes) {
      await relais.deposer(conversationId: conversationId, contenu: texte);
    }
    await _laisserFiler();
  }

  group('dépôt et livraison', () {
    test('déposé (disque), envoyé, livré : annoncé à l’écran puis retiré de la file et du disque', () async {
      final etats = suivreConv1();
      final livres = <ChatMessage>[];
      relais.livres('conv-1').listen(livres.add);

      await demarrerEtDeposer(['Bonjour']);

      expect(expediteur.appels, [(conversationId: 'conv-1', contenu: 'Bonjour')]);
      expect(livres.map((m) => m.id), ['srv-1']);
      expect(etats, ['', 'e1:aEnvoyer', 'e1:enCours', '']);
      expect(file.journal, ['e1:aEnvoyer', 'e1:enCours', '-e1']);
      expect(file.disque, isEmpty);
    });

    test('l’envoi est noté « en cours » sur le disque AVANT que la requête parte', () async {
      final retenue = Completer<void>();
      expediteur.programmer(IssueEnvoi.livre(_message('srv-1'), retenue: retenue));

      await demarrerEtDeposer(['Bonjour']);

      expect(expediteur.appels, hasLength(1));
      expect(file.enregistres.single.etat, EtatEnvoi.enCours);
      retenue.complete();
    });

    test('le livré est annoncé avant que l’envoi ne quitte la file (l’écran ne le perd jamais de vue)', () async {
      final ordre = <String>[];
      relais.suivre('conv-1').listen((e) => ordre.add('file:${_resume(e)}'));
      relais.livres('conv-1').listen((m) => ordre.add('livré:${m.id}'));

      await demarrerEtDeposer(['Bonjour']);

      expect(ordre.indexOf('livré:srv-1'), lessThan(ordre.lastIndexOf('file:')));
    });

    test('dépôt : texte, conversation, date (UTC), ordre et messages déjà vus conservés', () async {
      await relais.demarrer();
      expediteur.programmer(IssueEnvoi.echec(const EnvoiNonParvenu()));

      final envoi = await relais.deposer(conversationId: 'conv-1', contenu: 'Bonjour', dejaVus: {'m1'});

      expect(envoi.idLocal, 'e1');
      expect(envoi.creeLe, DateTime.utc(2026, 12, 26, 9, 30));
      expect(envoi.ordre, 1);
      expect(envoi.dejaVus, {'m1'});
      expect(envoi.etat, EtatEnvoi.aEnvoyer);
    });

    test('ordre de dépôt respecté, un seul envoi en vol à la fois', () async {
      final retenue = Completer<void>();
      expediteur.programmer(IssueEnvoi.livre(_message('srv-a'), retenue: retenue));

      await demarrerEtDeposer(['un', 'deux', 'trois']);
      expect(expediteur.appels.map((a) => a.contenu), ['un']);

      retenue.complete();
      await _laisserFiler();
      expect(expediteur.appels.map((a) => a.contenu), ['un', 'deux', 'trois']);
      expect(file.disque, isEmpty);
    });

    test('suivre : état courant dès l’abonnement, et seulement les envois de la conversation', () async {
      // Deux échecs : le dépôt dans conv-2 relance un essai, sur l’envoi le plus ancien (conv-1).
      expediteur
        ..programmer(IssueEnvoi.echec(const EnvoiNonParvenu()))
        ..programmer(IssueEnvoi.echec(const EnvoiNonParvenu()));
      await demarrerEtDeposer(['ici']);
      await relais.deposer(conversationId: 'conv-2', contenu: 'ailleurs');
      await _laisserFiler();

      final etats = suivreConv1();
      await _laisserFiler();

      expect(etats.first, 'e1:aEnvoyer réseau KO');
    });
  });

  group('pas de réseau (requête non parvenue)', () {
    test('remis « à envoyer », réseau annoncé indisponible, nouvel essai dans 2 s', () async {
      final etats = suivreConv1();
      expediteur.programmer(IssueEnvoi.echec(const EnvoiNonParvenu()));

      await demarrerEtDeposer(['Bonjour']);

      expect(etats.last, 'e1:aEnvoyer réseau KO');
      expect(planificateur.active!.delai, const Duration(seconds: 2));
      expect(file.enregistres.single.etat, EtatEnvoi.aEnvoyer);

      planificateur.declencher();
      await _laisserFiler();

      expect(expediteur.appels, hasLength(2));
      expect(etats.last, '');
    });

    test('délais croissants entre essais : 2, 4, 8, 16, 32 s puis une minute', () async {
      for (var i = 0; i < 7; i++) {
        expediteur.programmer(IssueEnvoi.echec(const EnvoiNonParvenu()));
      }
      await demarrerEtDeposer(['Bonjour']);
      for (var i = 0; i < 6; i++) {
        planificateur.declencher();
        await _laisserFiler();
      }

      expect(planificateur.delais, const [
        Duration(seconds: 2),
        Duration(seconds: 4),
        Duration(seconds: 8),
        Duration(seconds: 16),
        Duration(seconds: 32),
        Duration(minutes: 1),
        Duration(minutes: 1),
      ]);
    });

    test('un succès remet le délai à 2 s', () async {
      expediteur
        ..programmer(IssueEnvoi.echec(const EnvoiNonParvenu()))
        ..programmer(IssueEnvoi.echec(const EnvoiNonParvenu()));
      await demarrerEtDeposer(['un']);
      planificateur.declencher();
      await _laisserFiler();
      planificateur.declencher(); // livré
      await _laisserFiler();

      expediteur.programmer(IssueEnvoi.echec(const EnvoiNonParvenu()));
      await relais.deposer(conversationId: 'conv-1', contenu: 'deux');
      await _laisserFiler();

      expect(planificateur.active!.delai, const Duration(seconds: 2));
    });

    test('reprise signalée (réseau revenu, premier plan) : essai immédiat, l’essai différé est annulé', () async {
      expediteur.programmer(IssueEnvoi.echec(const EnvoiNonParvenu()));
      await demarrerEtDeposer(['Bonjour']);
      final differe = planificateur.active!;

      reprises.add(null);
      await _laisserFiler();

      expect(expediteur.appels, hasLength(2));
      expect(differe.annulee, isTrue);
      expect(file.disque, isEmpty);
    });

    test('rien ne part tant que le réseau manque : la file s’arrête au premier échec', () async {
      expediteur
        ..programmer(IssueEnvoi.echec(const EnvoiNonParvenu()))
        ..programmer(IssueEnvoi.echec(const EnvoiNonParvenu()));

      await demarrerEtDeposer(['un', 'deux']);

      expect(expediteur.appels.map((a) => a.contenu), ['un', 'un'],
          reason: 'le second dépôt, pendant l’essai, en déclenche un de plus (sur le plus ancien)');
      expect(file.enregistres.map((e) => e.etat), [EtatEnvoi.aEnvoyer, EtatEnvoi.aEnvoyer]);
    });

    test('dépôt pendant un essai qui échoue : un essai de plus, tout de suite', () async {
      final retenue = Completer<void>();
      expediteur
        ..programmer(IssueEnvoi.echec(const EnvoiNonParvenu(), retenue: retenue))
        ..programmer(IssueEnvoi.livre(_message('srv-1')));
      await demarrerEtDeposer(['un']);

      await relais.deposer(conversationId: 'conv-1', contenu: 'deux');
      retenue.complete();
      await _laisserFiler();

      expect(expediteur.appels.map((a) => a.contenu), ['un', 'un', 'deux']);
      expect(file.disque, isEmpty);
    });
  });

  group('sort inconnu (requête partie, réponse perdue)', () {
    test('non confirmé, et jamais renvoyé d’office : ni au délai, ni à la reprise', () async {
      final etats = suivreConv1();
      expediteur.programmer(IssueEnvoi.echec(const EnvoiIncertain()));

      await demarrerEtDeposer(['Bonjour']);
      reprises.add(null);
      await _laisserFiler();

      expect(expediteur.appels, hasLength(1));
      expect(etats.last, 'e1:nonConfirme');
      expect(file.enregistres.single.etat, EtatEnvoi.nonConfirme);
      expect(planificateur.taches, isEmpty, reason: 'rien d’autre à envoyer : aucun essai différé, même annulé ensuite');
    });

    test('les suivants attendent un délai (réseau instable), puis partent', () async {
      expediteur.programmer(IssueEnvoi.echec(const EnvoiIncertain()));
      await relais.deposer(conversationId: 'conv-1', contenu: 'un');
      await relais.deposer(conversationId: 'conv-1', contenu: 'deux');

      await relais.demarrer();
      await _laisserFiler();
      expect(expediteur.appels.map((a) => a.contenu), ['un']);
      expect(planificateur.active!.delai, const Duration(seconds: 2));

      planificateur.declencher();
      await _laisserFiler();
      expect(expediteur.appels.map((a) => a.contenu), ['un', 'deux']);
      expect(file.enregistres.map((e) => e.etat), [EtatEnvoi.nonConfirme]);
    });

    test('erreur imprévue de l’expéditeur : traitée comme un sort inconnu', () async {
      expediteur.programmer(IssueEnvoi.echec(StateError('défaut')));

      await demarrerEtDeposer(['Bonjour']);

      expect(file.enregistres.single.etat, EtatEnvoi.nonConfirme);
    });

    test('renvoyer (choix de l’utilisateur) : repasse « à envoyer » et part tout de suite', () async {
      expediteur.programmer(IssueEnvoi.echec(const EnvoiIncertain()));
      await demarrerEtDeposer(['Bonjour']);

      await relais.renvoyer('e1');
      await _laisserFiler();

      expect(expediteur.appels, hasLength(2));
      expect(file.disque, isEmpty);
    });

    test('confirmer : retire seulement les envois non confirmés', () async {
      expediteur
        ..programmer(IssueEnvoi.echec(const EnvoiIncertain()))
        ..programmer(IssueEnvoi.echec(const EnvoiRefuse(statut: 403)));
      await demarrerEtDeposer(['un']);
      await relais.deposer(conversationId: 'conv-1', contenu: 'deux');
      planificateur.active?.annuler();
      reprises.add(null);
      await _laisserFiler();
      expect(file.enregistres.map((e) => '${e.idLocal}:${e.etat.name}'), ['e1:nonConfirme', 'e2:refuse']);

      await relais.confirmer({'e1', 'e2', 'inconnu'});

      expect(file.enregistres.map((e) => e.idLocal), ['e2']);
    });
  });

  group('refus et session', () {
    test('refusé (4xx) : état refusé avec le motif du serveur, et la file passe au suivant', () async {
      expediteur.programmer(IssueEnvoi.echec(const EnvoiRefuse(statut: 403, motif: 'Accès refusé')));

      await demarrerEtDeposer(['un', 'deux']);

      expect(expediteur.appels.map((a) => a.contenu), ['un', 'deux']);
      final refuse = file.enregistres.single;
      expect(refuse.etat, EtatEnvoi.refuse);
      expect(refuse.motifRefus, 'Accès refusé');
    });

    test('refusé : le suivant déjà en file part sans attendre aucun autre déclencheur', () async {
      expediteur.programmer(IssueEnvoi.echec(const EnvoiRefuse(statut: 403)));
      await relais.deposer(conversationId: 'conv-1', contenu: 'un');
      await relais.deposer(conversationId: 'conv-1', contenu: 'deux');

      await relais.demarrer();
      await _laisserFiler();

      expect(expediteur.appels.map((a) => a.contenu), ['un', 'deux']);
      expect(planificateur.taches, isEmpty, reason: 'un refus ne déclenche pas d’essai différé');
    });

    test('renvoyer un refusé : sans effet', () async {
      expediteur.programmer(IssueEnvoi.echec(const EnvoiRefuse(statut: 400)));
      await demarrerEtDeposer(['un']);

      await relais.renvoyer('e1');
      await _laisserFiler();

      expect(expediteur.appels, hasLength(1));
    });

    test('session refusée (401) : remis « à envoyer », sans essai différé ; une reprise relance', () async {
      expediteur.programmer(IssueEnvoi.echec(const EnvoiSessionRefusee()));
      await demarrerEtDeposer(['Bonjour']);

      expect(file.enregistres.single.etat, EtatEnvoi.aEnvoyer);
      expect(planificateur.active, isNull);

      reprises.add(null);
      await _laisserFiler();
      expect(file.disque, isEmpty);
    });
  });

  group('abandon', () {
    test('abandonner : retiré de l’écran et du disque', () async {
      expediteur.programmer(IssueEnvoi.echec(const EnvoiIncertain()));
      await demarrerEtDeposer(['Bonjour']);
      final etats = suivreConv1();

      await relais.abandonner('e1');
      await _laisserFiler();

      expect(file.disque, isEmpty);
      expect(etats.last, '');
    });

    test('abandonner pendant l’envoi : refusé (sort inconnu), l’envoi se termine normalement', () async {
      final retenue = Completer<void>();
      expediteur.programmer(IssueEnvoi.livre(_message('srv-1'), retenue: retenue));
      await demarrerEtDeposer(['Bonjour']);

      await relais.abandonner('e1');
      expect(file.enregistres.single.etat, EtatEnvoi.enCours);

      retenue.complete();
      await _laisserFiler();
      expect(file.disque, isEmpty);
    });
  });

  group('démarrage', () {
    test('envoi resté « en cours » sur le disque (application tuée) : non confirmé, pas renvoyé', () async {
      file.disque['ancien'] = Map.of(envoiDeTest('ancien', etat: EtatEnvoi.enCours).versJson());

      await relais.demarrer();
      await _laisserFiler();

      expect(expediteur.appels, isEmpty);
      expect(file.enregistres.single.etat, EtatEnvoi.nonConfirme);
    });

    test('envois à faire enregistrés : repartent dans l’ordre ; un nouveau dépôt passe derrière', () async {
      file.disque['b'] = Map.of(envoiDeTest('b', ordre: 8, contenu: 'deux').versJson());
      file.disque['a'] = Map.of(envoiDeTest('a', ordre: 5, contenu: 'un').versJson());
      final retenue = Completer<void>();
      expediteur.programmer(IssueEnvoi.livre(_message('srv-a'), retenue: retenue));

      // Démarrage non attendu : le dépôt doit attendre la fin du rechargement pour passer derrière.
      unawaited(relais.demarrer());
      final nouveau = await relais.deposer(conversationId: 'conv-1', contenu: 'trois');
      retenue.complete();
      await _laisserFiler();

      expect(nouveau.ordre, 9);
      expect(expediteur.appels.map((a) => a.contenu), ['un', 'deux', 'trois']);
    });

    test('avant le démarrage, un dépôt attend : rien ne part', () async {
      await relais.deposer(conversationId: 'conv-1', contenu: 'Bonjour');
      await _laisserFiler();
      expect(expediteur.appels, isEmpty);

      await relais.demarrer();
      await _laisserFiler();
      expect(expediteur.appels, hasLength(1));
    });

    test('file illisible sur le disque : démarrage à vide, sans plantage', () async {
      file.erreurChargement = StateError('coffre illisible');

      await relais.demarrer();
      await relais.deposer(conversationId: 'conv-1', contenu: 'Bonjour');
      await _laisserFiler();

      expect(expediteur.appels, hasLength(1));
    });

    test('disque en panne : le message part quand même (la mémoire fait foi)', () async {
      file.erreurEcriture = StateError('disque plein');

      await demarrerEtDeposer(['Bonjour']);

      expect(expediteur.appels, hasLength(1));
    });

    test('démarrer deux fois : un seul abonnement aux reprises', () async {
      expediteur.programmer(IssueEnvoi.echec(const EnvoiNonParvenu()));
      await relais.demarrer();
      await relais.demarrer();
      await relais.deposer(conversationId: 'conv-1', contenu: 'Bonjour');
      await _laisserFiler();
      expediteur.programmer(IssueEnvoi.echec(const EnvoiNonParvenu()));

      reprises.add(null);
      await _laisserFiler();

      expect(expediteur.appels, hasLength(2));
    });
  });

  group('purge (déconnexion) et arrêt', () {
    test('purge pendant un envoi : la file est vide et la réponse est ignorée (rien écrit, rien annoncé)', () async {
      final retenue = Completer<void>();
      expediteur.programmer(IssueEnvoi.echec(const EnvoiNonParvenu(), retenue: retenue));
      await demarrerEtDeposer(['Bonjour']);
      final livres = <ChatMessage>[];
      relais.livres('conv-1').listen(livres.add);
      final etats = suivreConv1();
      file.journal.clear();

      await relais.purger();
      retenue.complete();
      await _laisserFiler();

      expect(etats.last, '');
      expect(file.journal, isEmpty, reason: 'aucune écriture pour la session close');
      expect(livres, isEmpty);
      expect(planificateur.active, isNull);
      final nouvelleSession = suivreConv1();
      await _laisserFiler();
      expect(nouvelleSession, [''], reason: 'ni « réseau KO » ni délai hérités de la session close');
    });

    test('purge pendant un envoi qui réussit : rien n’est annoncé ni écrit pour la session close', () async {
      final retenue = Completer<void>();
      expediteur.programmer(IssueEnvoi.livre(_message('srv-1'), retenue: retenue));
      await demarrerEtDeposer(['Bonjour']);
      final livres = <ChatMessage>[];
      relais.livres('conv-1').listen(livres.add);
      file.journal.clear();

      await relais.purger();
      retenue.complete();
      await _laisserFiler();

      expect(livres, isEmpty);
      expect(file.journal, isEmpty);
    });

    test('après une purge, la file repart pour la session suivante', () async {
      expediteur.programmer(IssueEnvoi.echec(const EnvoiNonParvenu()));
      await demarrerEtDeposer(['ancien']);
      await relais.purger();

      final envoi = await relais.deposer(conversationId: 'conv-1', contenu: 'nouveau');
      await _laisserFiler();

      expect(envoi.ordre, 1);
      expect(expediteur.appels.last.contenu, 'nouveau');
    });

    test('arrêter pendant un envoi : il passe non confirmé (réponse ignorée), et le reste après redémarrage',
        () async {
      final retenue = Completer<void>();
      expediteur.programmer(IssueEnvoi.livre(_message('srv-1'), retenue: retenue));
      await demarrerEtDeposer(['Bonjour']);

      await relais.arreter();
      retenue.complete();
      await _laisserFiler();
      expect(file.enregistres.single.etat, EtatEnvoi.nonConfirme);

      await relais.demarrer();
      await _laisserFiler();
      expect(expediteur.appels, hasLength(1), reason: 'jamais renvoyé d’office');
      expect(file.enregistres.single.etat, EtatEnvoi.nonConfirme);
    });

    test('arrêter : plus d’essai différé ni de reprise', () async {
      expediteur.programmer(IssueEnvoi.echec(const EnvoiNonParvenu()));
      await demarrerEtDeposer(['Bonjour']);
      final differe = planificateur.active!;

      await relais.arreter();
      reprises.add(null);
      await _laisserFiler();

      expect(differe.annulee, isTrue);
      expect(reprises.hasListener, isFalse);
      expect(expediteur.appels, hasLength(1));
    });
  });

  test('delaiApres : 2 s au premier échec, doublé ensuite, plafonné à une minute', () {
    expect([for (var n = 0; n <= 8; n++) RelaisEnvois.delaiApres(n).inSeconds], [2, 2, 4, 8, 16, 32, 60, 60, 60]);
  });
}

ChatMessage _message(String id) => ChatMessage(
      id: id,
      conversationId: 'conv-1',
      auteurId: 'u-client-1',
      auteurNom: 'Yao Kouassi',
      contenu: 'Bonjour',
      lu: false,
      createdAt: DateTime(2026, 12, 26, 10),
    );
