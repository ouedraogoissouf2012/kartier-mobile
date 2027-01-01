import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/chat/domain/entities/echec_enregistrement.dart';
import 'package:kartier_mobile/features/chat/domain/entities/enregistrement_vocal.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/enregistrement_vocal_cubit.dart';

import '../../../helpers/etats_emis.dart';
import '../../kyc/fakes/fakes_kyc.dart' show FakeReglagesApplication;
import '../fakes/fakes_vocal.dart';

/// Relève les erreurs signalées par les cubits (`addError`) : une anomalie ne doit jamais passer en
/// silence, un échec attendu (Failure, refus du micro) ne doit jamais y figurer.
class _Observateur extends BlocObserver {
  final List<Object> erreurs = [];

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    erreurs.add(error);
    super.onError(bloc, error, stackTrace);
  }
}

const _chemin1 = '/cache/messages-vocaux/enregistrements/enr-1.m4a';

void main() {
  late FakeEnregistreurVocal micro;
  late FakeMessageVocalRepository depot;
  late FakeMinuteur minuteur;
  late FakeReglagesApplication reglages;
  late _Observateur observateur;
  late EnregistrementVocalCubit cubit;

  setUp(() {
    observateur = _Observateur();
    Bloc.observer = observateur;
    micro = FakeEnregistreurVocal();
    depot = FakeMessageVocalRepository();
    minuteur = FakeMinuteur();
    reglages = FakeReglagesApplication();
    cubit = EnregistrementVocalCubit(
      conversationId: 'conv-1',
      enregistreur: micro,
      depot: depot,
      minuteur: minuteur,
      reglages: reglages,
    );
  });

  tearDown(() async {
    await cubit.close();
    Bloc.observer = const _ObservateurNeutre();
  });

  /// Démarre un enregistrement et laisse s'écouler [ecoule].
  Future<void> enregistrer({Duration ecoule = const Duration(seconds: 12)}) async {
    await cubit.demarrer();
    minuteur.dernier.ecoule = ecoule;
  }

  Future<void> enregistrerPuisArreter({Duration ecoule = const Duration(seconds: 12)}) async {
    await enregistrer(ecoule: ecoule);
    await cubit.arreter();
  }

  test('état initial : inactif, sans échec', () {
    expect(cubit.state, const EnregistrementInactif());
  });

  group('demarrer', () {
    test('micro autorisé : demande, puis enregistrement à 0:00, chronomètre au dixième de seconde', () async {
      final etats = await etatsEmisPendant(cubit, cubit.demarrer);

      expect(etats, const [
        DemandeMicro(),
        EnregistrementEnCours(ecoule: Duration.zero, niveaux: []),
      ]);
      expect(micro.autorisations, 1);
      expect(micro.demarrages, 1);
      expect(minuteur.chronometres.single.intervalle, const Duration(milliseconds: 100));
    });

    test('micro refusé : échec « accès refusé », rien n’est démarré', () async {
      micro.autorisation = false;

      final etats = await etatsEmisPendant(cubit, cubit.demarrer);

      expect(etats, const [DemandeMicro(), EnregistrementInactif(echec: AccesMicroRefuse())]);
      expect(micro.demarrages, 0);
      expect(minuteur.chronometres, isEmpty);
      expect(observateur.erreurs, isEmpty);
    });

    test('micro indisponible au démarrage (appel en cours…) : échec annoncé, pas d’anomalie', () async {
      micro.erreurDemarrage = microIndisponible;

      final etats = await etatsEmisPendant(cubit, cubit.demarrer);

      expect(etats, const [DemandeMicro(), EnregistrementInactif(echec: MicroIndisponible())]);
      expect(minuteur.chronometres, isEmpty);
      expect(observateur.erreurs, isEmpty);
    });

    test('erreur imprévue au démarrage : micro indisponible, anomalie signalée', () async {
      micro.erreurDemarrage = StateError('greffon');

      final etats = await etatsEmisPendant(cubit, cubit.demarrer);

      expect(etats.last, const EnregistrementInactif(echec: MicroIndisponible()));
      expect(observateur.erreurs, [isA<StateError>()]);
    });

    test('erreur imprévue pendant la demande d’autorisation : micro indisponible, anomalie signalée', () async {
      micro.erreurAutorisation = StateError('activité absente');

      final etats = await etatsEmisPendant(cubit, cubit.demarrer);

      expect(etats, const [DemandeMicro(), EnregistrementInactif(echec: MicroIndisponible())]);
      expect(micro.demarrages, 0);
      expect(observateur.erreurs, [isA<StateError>()]);
    });

    test('second appui pendant la demande d’autorisation : ignoré', () async {
      micro.autorisationRetenue = Completer<void>();

      final premier = cubit.demarrer();
      await Future<void>.delayed(Duration.zero);
      await cubit.demarrer();
      micro.autorisationRetenue!.complete();
      await premier;

      expect(micro.autorisations, 1);
      expect(micro.demarrages, 1);
    });

    test('après un échec : un nouvel essai est possible', () async {
      micro.autorisation = false;
      await cubit.demarrer();
      micro.autorisation = true;

      await cubit.demarrer();

      expect(cubit.state, isA<EnregistrementEnCours>());
    });

    test('pendant un enregistrement, un aperçu ou un envoi : sans effet', () async {
      await enregistrer();
      expect(await etatsEmisPendant(cubit, cubit.demarrer), isEmpty);

      await cubit.arreter();
      expect(await etatsEmisPendant(cubit, cubit.demarrer), isEmpty);

      depot.envoiRetenu = Completer<void>();
      final envoi = cubit.envoyer();
      await Future<void>.delayed(Duration.zero);
      expect(await etatsEmisPendant(cubit, cubit.demarrer), isEmpty);
      depot.envoiRetenu!.complete();
      await envoi;

      expect(micro.demarrages, 1);
    });

    test('page fermée pendant la demande d’autorisation : rien n’est démarré', () async {
      micro.autorisationRetenue = Completer<void>();
      final demarrage = cubit.demarrer();
      await Future<void>.delayed(Duration.zero);

      await cubit.close();
      micro.autorisationRetenue!.complete();
      await demarrage;

      expect(micro.demarrages, 0);
      expect(observateur.erreurs, isEmpty);
    });

    test('page fermée pendant le démarrage du micro : l’enregistrement est annulé dès qu’il démarre', () async {
      micro.demarrageRetenu = Completer<void>();
      final demarrage = cubit.demarrer();
      await Future<void>.delayed(Duration.zero);

      await cubit.close();
      micro.demarrageRetenu!.complete();
      await demarrage;

      expect(micro.enregistre, isFalse);
      expect(micro.effaces, [_chemin1]);
      expect(minuteur.chronometres, isEmpty);
      expect(observateur.erreurs, isEmpty);
    });
  });

  group('pendant l’enregistrement', () {
    test('chaque tic : temps écoulé et niveau sonore ajoutés', () async {
      micro.niveaux = const [0.2, 0.8];
      await cubit.demarrer();

      final etats = await etatsEmisPendant(cubit, () async {
        minuteur.dernier.tic(const Duration(milliseconds: 100));
        await Future<void>.delayed(Duration.zero);
        minuteur.dernier.tic(const Duration(milliseconds: 200));
      });

      expect(etats, const [
        EnregistrementEnCours(ecoule: Duration(milliseconds: 100), niveaux: [0.2]),
        EnregistrementEnCours(ecoule: Duration(milliseconds: 200), niveaux: [0.2, 0.8]),
      ]);
    });

    test('seuls les 40 derniers niveaux sont gardés', () async {
      micro.niveaux = [for (var i = 0; i < 45; i++) i / 100];
      await cubit.demarrer();

      for (var i = 1; i <= 45; i++) {
        minuteur.dernier.tic(Duration(milliseconds: 100 * i));
        await Future<void>.delayed(Duration.zero);
      }

      final etat = cubit.state as EnregistrementEnCours;
      expect(EnregistrementVocalCubit.niveauxAffiches, 40);
      expect(etat.niveaux, [for (var i = 5; i < 45; i++) i / 100]);
    });

    test('niveau illisible : silence affiché, l’enregistrement continue', () async {
      micro.erreurNiveau = StateError('amplitude');
      await cubit.demarrer();

      minuteur.dernier.tic(const Duration(milliseconds: 100));
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state, const EnregistrementEnCours(ecoule: Duration(milliseconds: 100), niveaux: [0]));
    });

    test('tic en retard (temps antérieur au dernier affiché) : ignoré', () async {
      await cubit.demarrer();
      minuteur.dernier.tic(const Duration(milliseconds: 300));
      await Future<void>.delayed(Duration.zero);

      final etats = await etatsEmisPendant(cubit, () async => minuteur.dernier.tic(const Duration(milliseconds: 200)));

      expect(etats, isEmpty);
    });

    test('60 s atteintes : arrêt automatique, durée maximale signalée', () async {
      await cubit.demarrer();

      minuteur.dernier.tic(const Duration(milliseconds: 59900));
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state, isA<EnregistrementEnCours>());
      expect(micro.arrets, 0);

      minuteur.dernier.tic(const Duration(milliseconds: 60000));
      await Future<void>.delayed(Duration.zero);

      expect(micro.arrets, 1);
      expect(minuteur.dernier.arrete, isTrue);
      expect(
        cubit.state,
        const EnregistrementPret(
          EnregistrementVocal(chemin: _chemin1, duree: Duration(seconds: 60), taille: 96000),
          dureeMaxAtteinte: true,
        ),
      );
    });

    test('tic tardif au-delà de 60 s : la durée annoncée reste 1:00', () async {
      await cubit.demarrer();

      minuteur.dernier.tic(const Duration(milliseconds: 60080));
      await Future<void>.delayed(Duration.zero);

      expect((cubit.state as EnregistrementPret).enregistrement.duree, const Duration(seconds: 60));
    });
  });

  group('arreter', () {
    test('enregistrement prêt à écouter et envoyer, avec la durée mesurée et la taille du fichier', () async {
      await enregistrer(ecoule: const Duration(milliseconds: 12500));

      final etats = await etatsEmisPendant(cubit, cubit.arreter);

      expect(etats, const [
        EnregistrementPret(EnregistrementVocal(chemin: _chemin1, duree: Duration(milliseconds: 12500), taille: 96000)),
      ]);
      expect(micro.arrets, 1);
      expect(minuteur.dernier.arrete, isTrue);
    });

    test('deux appuis rapprochés : un seul arrêt', () async {
      await enregistrer();
      micro.arretRetenu = Completer<void>();

      final premier = cubit.arreter();
      await Future<void>.delayed(Duration.zero);
      await cubit.arreter();
      micro.arretRetenu!.complete();
      await premier;

      expect(micro.arrets, 1);
    });

    test('tic reçu pendant l’arrêt : ignoré', () async {
      await enregistrer();
      micro.arretRetenu = Completer<void>();
      final arret = cubit.arreter();
      await Future<void>.delayed(Duration.zero);

      final etats = await etatsEmisPendant(cubit, () async {
        minuteur.dernier.tic(const Duration(seconds: 13));
        micro.arretRetenu!.complete();
        await arret;
      });

      expect(etats, [isA<EnregistrementPret>()]);
    });

    test('rien d’écrit : échec « vide »', () async {
      micro.tailleProduite = null;
      await enregistrer();

      await cubit.arreter();

      expect(cubit.state, const EnregistrementInactif(echec: EnregistrementVide()));
    });

    test('moins d’une seconde : échec « trop court », fichier effacé', () async {
      await enregistrer(ecoule: const Duration(milliseconds: 600));

      await cubit.arreter();

      expect(cubit.state, const EnregistrementInactif(echec: EnregistrementTropCourt()));
      expect(micro.effaces, [_chemin1]);
    });

    test('fichier de plus de 2 Mio : échec « trop volumineux », fichier effacé', () async {
      micro.tailleProduite = 2 * 1024 * 1024 + 1;
      await enregistrer();

      await cubit.arreter();

      expect(cubit.state, const EnregistrementInactif(echec: EnregistrementTropVolumineux(2 * 1024 * 1024 + 1)));
      expect(micro.effaces, [_chemin1]);
    });

    test('hors enregistrement : sans effet', () async {
      expect(await etatsEmisPendant(cubit, cubit.arreter), isEmpty);
      expect(micro.arrets, 0);
    });

    test('page fermée pendant l’arrêt : le fichier est effacé', () async {
      await enregistrer();
      micro.arretRetenu = Completer<void>();
      final arret = cubit.arreter();
      await Future<void>.delayed(Duration.zero);

      await cubit.close();
      micro.arretRetenu!.complete();
      await arret;

      expect(micro.effaces, contains(_chemin1));
      expect(observateur.erreurs, isEmpty);
    });
  });

  group('annuler', () {
    test('pendant l’enregistrement : micro coupé, fichier effacé, retour à l’inactif', () async {
      await enregistrer();

      final etats = await etatsEmisPendant(cubit, cubit.annuler);

      expect(etats, const [EnregistrementInactif()]);
      expect(micro.annulations, 1);
      expect(micro.effaces, [_chemin1]);
      expect(minuteur.dernier.arrete, isTrue);
    });

    test('enregistrement prêt : fichier effacé, retour à l’inactif', () async {
      await enregistrerPuisArreter();

      final etats = await etatsEmisPendant(cubit, cubit.annuler);

      expect(etats, const [EnregistrementInactif()]);
      expect(micro.effaces, [_chemin1]);
    });

    test('pendant l’envoi : sans effet (le message part)', () async {
      await enregistrerPuisArreter();
      depot.envoiRetenu = Completer<void>();
      final envoi = cubit.envoyer();
      await Future<void>.delayed(Duration.zero);

      await cubit.annuler();
      expect(cubit.state, isA<EnvoiVocalEnCours>());
      depot.envoiRetenu!.complete();
      await envoi;
      expect(micro.effaces, [_chemin1]);
    });

    test('inactif : sans effet', () async {
      expect(await etatsEmisPendant(cubit, cubit.annuler), isEmpty);
    });
  });

  group('envoyer', () {
    const enregistrement = EnregistrementVocal(chemin: _chemin1, duree: Duration(seconds: 12), taille: 96000);

    test('envoi avec progression, fichier effacé, message rendu, retour à l’inactif', () async {
      await enregistrerPuisArreter();
      late ResultatEnvoiVocal resultat;

      final etats = await etatsEmisPendant(cubit, () async => resultat = await cubit.envoyer());

      expect(etats, const [
        EnvoiVocalEnCours(enregistrement),
        EnvoiVocalEnCours(enregistrement, part: 0.5),
        EnvoiVocalEnCours(enregistrement, part: 1.0),
        EnregistrementInactif(),
      ]);
      expect(depot.envois.single.conversationId, 'conv-1');
      expect(depot.envois.single.enregistrement, enregistrement);
      expect(resultat, isA<EnvoiVocalReussi>().having((r) => r.message.id, 'message', 'm-vocal'));
      expect(micro.effaces, [_chemin1]);
    });

    final echecs = <(String, Object, EchecEnvoiVocal)>[
      ('hors ligne', const NetworkFailure(), const EchecEnvoiVocal(CauseEchecEnvoiVocal.horsLigne)),
      (
        'refus du serveur (400), avec son motif',
        const ValidationFailure('Le message vocal dépasse 60 secondes (durée mesurée : 61,1 s)'),
        const EchecEnvoiVocal(CauseEchecEnvoiVocal.refuse,
            motif: 'Le message vocal dépasse 60 secondes (durée mesurée : 61,1 s)'),
      ),
      (
        'trop volumineux (413), avec son motif',
        const PayloadTooLargeFailure('Le message vocal dépasse la taille maximale de 2 Mo'),
        const EchecEnvoiVocal(CauseEchecEnvoiVocal.tropVolumineux,
            motif: 'Le message vocal dépasse la taille maximale de 2 Mo'),
      ),
      ('conversation inaccessible (403)', const ForbiddenFailure(), const EchecEnvoiVocal(CauseEchecEnvoiVocal.accesRefuse)),
      ('session expirée (401)', const UnauthorizedFailure(), const EchecEnvoiVocal(CauseEchecEnvoiVocal.sessionExpiree)),
      (
        'type de contenu refusé (415) : motif technique non repris',
        const UnsupportedMediaTypeFailure('Type de contenu non pris en charge : attendu multipart/form-data'),
        const EchecEnvoiVocal(CauseEchecEnvoiVocal.inconnue),
      ),
      ('erreur du serveur', const ServerFailure('Réponse HTTP 500'), const EchecEnvoiVocal(CauseEchecEnvoiVocal.inconnue)),
    ];
    for (final (cas, erreur, echec) in echecs) {
      test('$cas : l’enregistrement reste, avec la cause', () async {
        await enregistrerPuisArreter();
        depot.erreurEnvoi = erreur;

        final resultat = await cubit.envoyer();

        expect(cubit.state, EnregistrementPret(enregistrement, echec: echec));
        expect(resultat, EnvoiVocalEchoue(echec));
        expect(micro.effaces, isEmpty);
        expect(observateur.erreurs, isEmpty);
      });
    }

    test('erreur imprévue : cause inconnue, anomalie signalée', () async {
      await enregistrerPuisArreter();
      depot.erreurEnvoi = StateError('fichier disparu');

      final resultat = await cubit.envoyer();

      expect(resultat, const EnvoiVocalEchoue(EchecEnvoiVocal(CauseEchecEnvoiVocal.inconnue)));
      expect(observateur.erreurs, [isA<StateError>()]);
    });

    test('peutReessayer : seulement hors ligne ou cause inconnue', () {
      expect(
        {for (final cause in CauseEchecEnvoiVocal.values) cause: cause.peutReessayer},
        {
          CauseEchecEnvoiVocal.horsLigne: true,
          CauseEchecEnvoiVocal.refuse: false,
          CauseEchecEnvoiVocal.tropVolumineux: false,
          CauseEchecEnvoiVocal.accesRefuse: false,
          CauseEchecEnvoiVocal.sessionExpiree: false,
          CauseEchecEnvoiVocal.inconnue: true,
        },
      );
    });

    test('nouvel essai après un échec : envoyé', () async {
      await enregistrerPuisArreter();
      depot.erreurEnvoi = const NetworkFailure();
      await cubit.envoyer();
      depot.erreurEnvoi = null;

      final resultat = await cubit.envoyer();

      expect(resultat, isA<EnvoiVocalReussi>());
      expect(depot.envois, hasLength(2));
      expect(cubit.state, const EnregistrementInactif());
    });

    test('rien de prêt : ignoré, rien n’est envoyé', () async {
      expect(await cubit.envoyer(), const EnvoiVocalIgnore());

      await enregistrer();
      expect(await cubit.envoyer(), const EnvoiVocalIgnore());

      expect(depot.envois, isEmpty);
    });

    test('second appui pendant l’envoi : ignoré', () async {
      await enregistrerPuisArreter();
      depot.envoiRetenu = Completer<void>();
      final premier = cubit.envoyer();
      await Future<void>.delayed(Duration.zero);

      expect(await cubit.envoyer(), const EnvoiVocalIgnore());
      depot.envoiRetenu!.complete();
      await premier;
      expect(depot.envois, hasLength(1));
    });

    test('progression tardive (après la réponse) : ignorée', () async {
      await enregistrerPuisArreter();
      await cubit.envoyer();

      final etats = await etatsEmisPendant(cubit, () async => depot.derniereProgression!(0.7));

      expect(etats, isEmpty);
    });

    test('page fermée pendant l’envoi : résultat ignoré, fichier effacé', () async {
      await enregistrerPuisArreter();
      depot.envoiRetenu = Completer<void>();
      final envoi = cubit.envoyer();
      await Future<void>.delayed(Duration.zero);

      await cubit.close();
      depot.envoiRetenu!.complete();

      expect(await envoi, const EnvoiVocalIgnore());
      expect(micro.effaces, contains(_chemin1));
      expect(observateur.erreurs, isEmpty);
    });
  });

  group('oublierEchec', () {
    test('l’explication d’un échec est retirée', () async {
      micro.autorisation = false;
      await cubit.demarrer();

      cubit.oublierEchec();

      expect(cubit.state, const EnregistrementInactif());
    });

    test('sans échec affiché : sans effet', () async {
      expect(await etatsEmisPendant(cubit, () async => cubit.oublierEchec()), isEmpty);
    });
  });

  group('ouvrirReglages', () {
    test('rend vrai si la page des réglages s’est ouverte', () async {
      expect(await cubit.ouvrirReglages(), isTrue);
      expect(reglages.ouvertures, 1);
    });

    test('réglages indisponibles : faux', () async {
      reglages.resultat = false;
      expect(await cubit.ouvrirReglages(), isFalse);
    });

    test('erreur à l’ouverture : faux, anomalie signalée', () async {
      reglages.erreur = StateError('activité');
      expect(await cubit.ouvrirReglages(), isFalse);
      expect(observateur.erreurs, [isA<StateError>()]);
    });
  });

  group('close', () {
    test('pendant l’enregistrement : micro coupé, fichier effacé, micro libéré', () async {
      await enregistrer();

      await cubit.close();

      expect(micro.annulations, greaterThanOrEqualTo(1));
      expect(micro.effaces, [_chemin1]);
      expect(micro.liberations, 1);
      expect(minuteur.dernier.arrete, isTrue);
    });

    test('enregistrement prêt non envoyé : fichier effacé', () async {
      await enregistrerPuisArreter();

      await cubit.close();

      expect(micro.effaces, [_chemin1]);
      expect(micro.liberations, 1);
    });

    test('inactif : micro libéré, rien à effacer', () async {
      await cubit.close();

      expect(micro.effaces, isEmpty);
      expect(micro.liberations, 1);
    });
  });
}

class _ObservateurNeutre extends BlocObserver {
  const _ObservateurNeutre();
}
