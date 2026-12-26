import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/chat/domain/services/lecteur_audio.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/lecture_vocale_cubit.dart';

import '../../../helpers/etats_emis.dart';
import '../fakes/fakes_vocal.dart';

class _Observateur extends BlocObserver {
  final List<Object> erreurs = [];

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    erreurs.add(error);
    super.onError(bloc, error, stackTrace);
  }
}

class _ObservateurNeutre extends BlocObserver {
  const _ObservateurNeutre();
}

const _douzeSecondes = Duration(milliseconds: 12340);

void main() {
  late FakeLecteurAudio lecteur;
  late FakeMessageVocalRepository depot;
  late FakeFichiersVocaux fichiers;
  late _Observateur observateur;
  late LectureVocaleCubit cubit;

  final m1 = SourceMessage.depuis(messageVocalDeTest('m1'));
  final m2 = SourceMessage.depuis(messageVocalDeTest('m2', duree: const Duration(seconds: 3)));
  const apercu = SourceFichier('/cache/messages-vocaux/enregistrements/enr-1.m4a', Duration(seconds: 7));

  setUp(() {
    observateur = _Observateur();
    Bloc.observer = observateur;
    lecteur = FakeLecteurAudio();
    depot = FakeMessageVocalRepository();
    fichiers = FakeFichiersVocaux();
    cubit = LectureVocaleCubit(lecteur: lecteur, depot: depot, fichiers: fichiers);
  });

  tearDown(() async {
    await cubit.close();
    Bloc.observer = const _ObservateurNeutre();
  });

  Future<void> vider() => Future<void>.delayed(Duration.zero);

  test('état initial : rien ne joue', () {
    expect(cubit.state, const EtatLectureVocale());
    expect(cubit.state.phaseDe(m1.cle), PhaseLecture.arretee);
  });

  test('clés : une par message, une par fichier', () {
    expect(m1.cle, 'message:m1');
    expect(apercu.cle, 'fichier:/cache/messages-vocaux/enregistrements/enr-1.m4a');
    expect(m1.dureeAnnoncee, _douzeSecondes);
    expect(apercu.dureeAnnoncee, const Duration(seconds: 7));
  });

  group('basculer : premier appui', () {
    test('message : téléchargé dans le cache, ouvert, joué', () async {
      final etats = await etatsEmisPendant(cubit, () => cubit.basculer(m1));

      expect(etats, const [
        EtatLectureVocale(cle: 'message:m1', phase: PhaseLecture.chargement, duree: _douzeSecondes),
        EtatLectureVocale(cle: 'message:m1', phase: PhaseLecture.lecture, duree: _douzeSecondes),
      ]);
      expect(depot.lectures.single.chemin, '/api/v1/messages/audio/m1');
      final fichier = fichiers.ecoutes.keys.single;
      expect(fichiers.ecoutes[fichier], depot.octets);
      expect(lecteur.commandes, ['ouvrir $fichier', 'lire']);
    });

    test('durée connue du lecteur : elle remplace la durée annoncée', () async {
      lecteur.dureeOuverte = const Duration(milliseconds: 12500);

      await cubit.basculer(m1);

      expect(cubit.state.duree, const Duration(milliseconds: 12500));
    });

    test('durée inconnue du lecteur : la durée annoncée reste', () async {
      lecteur.dureeOuverte = null;

      await cubit.basculer(m1);

      expect(cubit.state.duree, _douzeSecondes);
    });

    test('fichier local (aperçu avant envoi) : ouvert directement, rien n’est téléchargé', () async {
      lecteur.dureeOuverte = null;

      final etats = await etatsEmisPendant(cubit, () => cubit.basculer(apercu));

      expect(etats.last, EtatLectureVocale(cle: apercu.cle, phase: PhaseLecture.lecture, duree: const Duration(seconds: 7)));
      expect(depot.lectures, isEmpty);
      expect(lecteur.commandes, ['ouvrir /cache/messages-vocaux/enregistrements/enr-1.m4a', 'lire']);
    });
  });

  group('basculer : même piste', () {
    test('en lecture : pause, position gardée', () async {
      await cubit.basculer(m1);
      lecteur.emettre(const EtatLecteur(enLecture: true, position: Duration(seconds: 3)));
      await vider();

      final etats = await etatsEmisPendant(cubit, () => cubit.basculer(m1));

      expect(etats, const [
        EtatLectureVocale(
            cle: 'message:m1', phase: PhaseLecture.pause, position: Duration(seconds: 3), duree: _douzeSecondes),
      ]);
      expect(lecteur.commandes.last, 'pause');
    });

    test('en pause : reprise', () async {
      await cubit.basculer(m1);
      await cubit.basculer(m1);

      await cubit.basculer(m1);

      expect(cubit.state.phase, PhaseLecture.lecture);
      expect(lecteur.commandes, [startsWith('ouvrir'), 'lire', 'pause', 'lire']);
    });

    test('pendant le chargement : ignoré', () async {
      depot.lecturesRetenues['/api/v1/messages/audio/m1'] = Completer<void>();
      final premier = cubit.basculer(m1);
      await vider();

      await cubit.basculer(m1);
      depot.lecturesRetenues['/api/v1/messages/audio/m1']!.complete();
      await premier;

      expect(depot.lectures, hasLength(1));
      expect(lecteur.commandes, [startsWith('ouvrir'), 'lire']);
    });

    test('après la fin : rejouée depuis le cache, sans nouveau téléchargement', () async {
      await cubit.basculer(m1);
      lecteur.emettre(const EtatLecteur(enLecture: false, position: _douzeSecondes, termine: true));
      await vider();

      await cubit.basculer(m1);

      expect(depot.lectures, hasLength(1));
      final fichier = fichiers.ecoutes.keys.single;
      expect(lecteur.commandes, ['ouvrir $fichier', 'lire', 'arreter', 'ouvrir $fichier', 'lire']);
      expect(cubit.state.phase, PhaseLecture.lecture);
    });
  });

  group('un seul vocal à la fois', () {
    test('une autre piste : la première est arrêtée avant d’ouvrir la seconde', () async {
      await cubit.basculer(m1);

      final etats = await etatsEmisPendant(cubit, () => cubit.basculer(m2));

      expect(etats, const [
        EtatLectureVocale(cle: 'message:m2', phase: PhaseLecture.chargement, duree: Duration(seconds: 3)),
        EtatLectureVocale(cle: 'message:m2', phase: PhaseLecture.lecture, duree: _douzeSecondes),
      ]);
      expect(lecteur.commandes, [startsWith('ouvrir'), 'lire', 'arreter', startsWith('ouvrir'), 'lire']);
      expect(cubit.state.phaseDe(m1.cle), PhaseLecture.arretee);
    });

    test('seconde piste choisie pendant le téléchargement de la première : la première ne joue jamais', () async {
      depot.lecturesRetenues['/api/v1/messages/audio/m1'] = Completer<void>();
      final premier = cubit.basculer(m1);
      await vider();

      await cubit.basculer(m2);
      depot.lecturesRetenues['/api/v1/messages/audio/m1']!.complete();
      await premier;

      expect(cubit.state.cle, 'message:m2');
      expect(cubit.state.phase, PhaseLecture.lecture);
      expect(lecteur.commandes.where((c) => c == 'lire'), hasLength(1));
      expect(lecteur.fichierOuvert, isNot(isNull));
      expect(lecteur.commandes.where((c) => c.startsWith('ouvrir')), hasLength(1));
    });

    test('seconde piste choisie pendant l’ouverture de la première : la première n’est pas jouée', () async {
      // Seule l'ouverture du message téléchargé (1er fichier écrit) tarde : celle de l'aperçu répondrait aussitôt
      // si les commandes n'étaient pas exécutées dans l'ordre des demandes.
      final ouverture = lecteur.ouverturesRetenues['/cache/messages-vocaux/ecoutes/e1'] = Completer<void>();
      final premier = cubit.basculer(m1);
      await vider();

      final second = cubit.basculer(apercu);
      await vider();
      ouverture.complete();
      await premier;
      await second;

      expect(cubit.state.cle, apercu.cle);
      expect(lecteur.commandes.where((c) => c == 'lire'), hasLength(1));
      expect(lecteur.fichierOuvert, apercu.chemin);
    });
  });

  group('états du lecteur', () {
    test('la position avance pendant la lecture', () async {
      await cubit.basculer(m1);

      final etats = await etatsEmisPendant(cubit, () async {
        lecteur.emettre(const EtatLecteur(enLecture: true, position: Duration(seconds: 1)));
        await vider();
        lecteur.emettre(const EtatLecteur(enLecture: true, position: Duration(seconds: 2), duree: _douzeSecondes));
      });

      expect(etats.map((e) => e.position), const [Duration(seconds: 1), Duration(seconds: 2)]);
      expect(etats.every((e) => e.phase == PhaseLecture.lecture), isTrue);
    });

    test('fin du fichier : lecteur arrêté, plus rien d’actif', () async {
      await cubit.basculer(m1);

      final etats = await etatsEmisPendant(
          cubit, () async => lecteur.emettre(const EtatLecteur(enLecture: false, position: _douzeSecondes, termine: true)));

      expect(etats, const [EtatLectureVocale()]);
      expect(lecteur.commandes.last, 'arreter');
    });

    test('pause imposée par le système (appel entrant) après le début de la lecture : en pause', () async {
      await cubit.basculer(m1);
      lecteur.emettre(const EtatLecteur(enLecture: true, position: Duration(seconds: 2)));
      await vider();

      lecteur.emettre(const EtatLecteur(enLecture: false, position: Duration(seconds: 2)));
      await vider();

      expect(cubit.state.phase, PhaseLecture.pause);
      expect(cubit.state.position, const Duration(seconds: 2));
    });

    test('état « arrêté » antérieur au début effectif de la lecture : ignoré (pas de fausse pause)', () async {
      await cubit.basculer(m1);

      lecteur.emettre(const EtatLecteur(enLecture: false, position: Duration.zero));
      await vider();

      expect(cubit.state.phase, PhaseLecture.lecture);
    });

    test('états reçus pendant le chargement ou sans piste active : ignorés', () async {
      final sansPiste = await etatsEmisPendant(
          cubit, () async => lecteur.emettre(const EtatLecteur(enLecture: true, position: Duration(seconds: 1))));
      expect(sansPiste, isEmpty);

      lecteur.ouvertureRetenue = Completer<void>();
      final chargement = cubit.basculer(m1);
      await vider();
      final pendant = await etatsEmisPendant(
          cubit, () async => lecteur.emettre(const EtatLecteur(enLecture: true, position: Duration(seconds: 5))));
      expect(pendant, isEmpty);
      lecteur.ouvertureRetenue!.complete();
      await chargement;
    });
  });

  group('chercher', () {
    test('piste active : le lecteur se place, la position suit aussitôt', () async {
      await cubit.basculer(m1);

      await cubit.chercher(m1, const Duration(seconds: 5));

      expect(lecteur.commandes.last, 'chercher 5000');
      expect(cubit.state.position, const Duration(seconds: 5));
    });

    test('en pause : possible, la pause demeure', () async {
      await cubit.basculer(m1);
      await cubit.basculer(m1);

      await cubit.chercher(m1, const Duration(seconds: 4));

      expect(cubit.state.phase, PhaseLecture.pause);
      expect(cubit.state.position, const Duration(seconds: 4));
    });

    test('autre piste que l’active : ignoré', () async {
      await cubit.basculer(m1);

      await cubit.chercher(m2, const Duration(seconds: 1));

      expect(lecteur.commandes.where((c) => c.startsWith('chercher')), isEmpty);
    });
  });

  group('arreter et mettreEnPause', () {
    test('arreter : lecteur arrêté, plus rien d’actif', () async {
      await cubit.basculer(m1);

      final etats = await etatsEmisPendant(cubit, cubit.arreter);

      expect(etats, const [EtatLectureVocale()]);
      expect(lecteur.commandes.last, 'arreter');
    });

    test('arreter pendant un téléchargement : rien ne jouera', () async {
      depot.lecturesRetenues['/api/v1/messages/audio/m1'] = Completer<void>();
      final chargement = cubit.basculer(m1);
      await vider();

      await cubit.arreter();
      depot.lecturesRetenues['/api/v1/messages/audio/m1']!.complete();
      await chargement;

      expect(cubit.state, const EtatLectureVocale());
      expect(lecteur.commandes, isNot(contains('lire')));
    });

    test('arreter sans rien d’actif : sans effet', () async {
      expect(await etatsEmisPendant(cubit, cubit.arreter), isEmpty);
    });

    test('arreterApercu : l’aperçu qui joue est arrêté', () async {
      await cubit.basculer(apercu);

      await cubit.arreterApercu();

      expect(cubit.state, const EtatLectureVocale());
      expect(lecteur.commandes.last, 'arreter');
    });

    test('arreterApercu : un message de la conversation continue', () async {
      await cubit.basculer(m1);

      final etats = await etatsEmisPendant(cubit, cubit.arreterApercu);

      expect(etats, isEmpty);
      expect(cubit.state.phase, PhaseLecture.lecture);
      expect(lecteur.commandes, isNot(contains('arreter')));
    });

    test('arreterApercu : aperçu terminé puis message lancé : le message continue', () async {
      await cubit.basculer(apercu);
      lecteur.emettre(const EtatLecteur(enLecture: false, position: Duration(seconds: 7), termine: true));
      await vider();
      await cubit.basculer(m1);

      await cubit.arreterApercu();

      expect(cubit.state.cle, m1.cle);
    });

    test('mettreEnPause pendant la lecture : en pause', () async {
      await cubit.basculer(m1);

      await cubit.mettreEnPause();

      expect(cubit.state.phase, PhaseLecture.pause);
      expect(lecteur.commandes.last, 'pause');
    });

    test('mettreEnPause hors lecture : sans effet', () async {
      await cubit.mettreEnPause();
      await cubit.basculer(m1);
      await cubit.basculer(m1);
      final avant = List.of(lecteur.commandes);

      await cubit.mettreEnPause();

      expect(lecteur.commandes, avant);
    });
  });

  group('échecs', () {
    final cas = <(String, Object, EchecLecture)>[
      ('hors ligne', const NetworkFailure(), EchecLecture.horsLigne),
      ('message inaccessible (403)', const ForbiddenFailure(), EchecLecture.indisponible),
      ('message introuvable (404)', const NotFoundFailure('Ressource introuvable'), EchecLecture.indisponible),
      ('session expirée (401)', const UnauthorizedFailure(), EchecLecture.sessionExpiree),
      ('erreur du serveur', const ServerFailure('Réponse HTTP 500'), EchecLecture.inconnue),
    ];
    for (final (libelle, erreur, echec) in cas) {
      test('téléchargement, $libelle : échec $echec sur cette piste, rien n’est joué', () async {
        depot.erreurLecture = erreur;

        final etats = await etatsEmisPendant(cubit, () => cubit.basculer(m1));

        expect(etats.last, EtatLectureVocale(cle: 'message:m1', duree: _douzeSecondes, echec: echec));
        expect(cubit.state.echecDe(m1.cle), echec);
        expect(cubit.state.echecDe(m2.cle), isNull);
        expect(lecteur.commandes, isEmpty);
        expect(observateur.erreurs, isEmpty);
      });
    }

    test('fichier illisible par le lecteur : échec « illisible »', () async {
      lecteur.erreurOuverture = const LectureImpossible();

      await cubit.basculer(m1);

      expect(cubit.state.echecDe(m1.cle), EchecLecture.illisible);
      expect(lecteur.commandes, isNot(contains('lire')));
      expect(observateur.erreurs, isEmpty);
    });

    test('erreur imprévue : échec « inconnue », anomalie signalée', () async {
      lecteur.erreurOuverture = StateError('lecteur');

      await cubit.basculer(m1);

      expect(cubit.state.echecDe(m1.cle), EchecLecture.inconnue);
      expect(observateur.erreurs, [isA<StateError>()]);
    });

    test('nouvel appui après un échec : nouvelle tentative', () async {
      depot.erreurLecture = const NetworkFailure();
      await cubit.basculer(m1);
      depot.erreurLecture = null;

      await cubit.basculer(m1);

      expect(cubit.state.phase, PhaseLecture.lecture);
      expect(cubit.state.echec, isNull);
      expect(depot.lectures, hasLength(2));
    });

    test('peutReessayer : hors ligne et cause inconnue', () {
      expect(
        {for (final echec in EchecLecture.values) echec: echec.peutReessayer},
        {
          EchecLecture.horsLigne: true,
          EchecLecture.indisponible: false,
          EchecLecture.sessionExpiree: false,
          EchecLecture.illisible: false,
          EchecLecture.inconnue: true,
        },
      );
    });
  });

  group('close', () {
    test('lecteur libéré, messages téléchargés effacés, aperçu laissé à son propriétaire', () async {
      await cubit.basculer(m1);
      await cubit.basculer(m2);
      await cubit.basculer(apercu);
      final telecharges = fichiers.ecoutes.keys.toList();

      await cubit.close();

      expect(lecteur.libere, isTrue);
      expect(fichiers.effaces, unorderedEquals(telecharges));
      expect(fichiers.effaces, hasLength(2));
      expect(fichiers.effaces, isNot(contains(apercu.chemin)));
    });

    test('ouverture qui ne répond plus : la fermeture ne l’attend pas', () async {
      lecteur.ouvertureRetenue = Completer<void>();
      unawaited(cubit.basculer(m1));
      await vider();

      await cubit.close().timeout(const Duration(seconds: 5));

      expect(lecteur.libere, isTrue);
    });

    test('téléchargement terminé après la fermeture : son fichier est effacé aussi', () async {
      depot.lecturesRetenues['/api/v1/messages/audio/m1'] = Completer<void>();
      final chargement = cubit.basculer(m1);
      await vider();

      await cubit.close();
      depot.lecturesRetenues['/api/v1/messages/audio/m1']!.complete();
      await chargement;

      expect(fichiers.ecoutes, isEmpty);
      expect(fichiers.effaces, isEmpty, reason: 'rien n’est écrit après la fermeture (pas d’écriture puis effacement)');
      expect(lecteur.commandes, isNot(contains('lire')));
      expect(observateur.erreurs, isEmpty);
    });
  });
}
