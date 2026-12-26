import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/cause_echec_chargement.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/revue/domain/entities/revue_demande.dart';
import 'package:kartier_mobile/features/revue/domain/entities/saisie_revue.dart';
import 'package:kartier_mobile/features/revue/presentation/viewmodels/revue_cubit.dart';

import '../../../helpers/etats_emis.dart';
import '../fakes/fake_revue_repository.dart';
import '../fakes/revues_exemples.dart';

/// Résume un état : statut de la revue, notes donnée et reçue, envoi en cours.
String _resume(RevueState etat) => switch (etat) {
      RevueInitiale() => 'initiale',
      RevueChargement() => 'chargement',
      RevueEchec(:final cause) => 'échec ${cause.name}',
      RevueChargee(:final revue, :final envoiEnCours) => [
          revue.statut.name,
          if (revue.noteDonnee case final donnee?) 'donnée ${donnee.note}',
          if (revue.noteRecue case final recue?) 'reçue ${recue.note}',
          if (envoiEnCours) '[envoi]',
        ].join(' '),
    };

class _ObservateurErreurs extends BlocObserver {
  final List<Object> erreurs = [];

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    erreurs.add(error);
    super.onError(bloc, error, stackTrace);
  }
}

void main() {
  late FakeRevueRepository depot;
  late RevueCubit cubit;

  final saisie = SaisieRevue.valider(note: 4, commentaire: 'Travail soigné')!;

  setUp(() {
    depot = FakeRevueRepository();
    cubit = RevueCubit(depot, demandeId: idDemandeExemple);
  });

  tearDown(() => cubit.close());

  Future<List<String>> resumesPendant(Future<void> Function() action, {RevueCubit? de}) async =>
      (await etatsEmisPendant(de ?? cubit, action)).map(_resume).toList();

  /// Cubit observé : l'observateur des blocs est capturé à la construction du cubit.
  RevueCubit cubitObserve(_ObservateurErreurs observateur) {
    final precedent = Bloc.observer;
    Bloc.observer = observateur;
    addTearDown(() => Bloc.observer = precedent);
    final observe = RevueCubit(depot, demandeId: idDemandeExemple);
    addTearDown(observe.close);
    return observe;
  }

  test('état initial', () {
    expect(_resume(cubit.state), 'initiale');
  });

  group('charger (ouverture de la feuille)', () {
    test('succès : chargement, puis la revue du serveur pour CETTE demande', () async {
      depot.revue = revueEnAttente();

      expect(await resumesPendant(cubit.charger), ['chargement', 'enAttente donnée 4']);
      expect(depot.consultations, [idDemandeExemple]);
      expect((cubit.state as RevueChargee).revue, revueEnAttente());
    });

    for (final (nom, erreur, cause) in [
      ('hors ligne', const NetworkFailure(), CauseEchecChargement.horsLigne),
      ('demande inconnue (404)', const NotFoundFailure('Demande introuvable'), CauseEchecChargement.introuvable),
      // Pour le lecteur, la demande d'autrui est introuvable : même message, rien à réessayer
      // (le backend unifiera peut-être les deux réponses, kartier-backend #85).
      ('demande d’autrui (403)', const ForbiddenFailure(), CauseEchecChargement.introuvable),
      ('erreur du serveur', const ServerFailure('Réponse HTTP 500'), CauseEchecChargement.inconnue),
      ('session expirée (401)', const UnauthorizedFailure(), CauseEchecChargement.inconnue),
    ]) {
      test('échec $nom : ${cause.name}', () async {
        depot.erreurConsultation = erreur;

        expect(await resumesPendant(cubit.charger), ['chargement', 'échec ${cause.name}']);
      });
    }

    test('« Réessayer » après un échec : relit la revue', () async {
      depot.erreurConsultation = const NetworkFailure();
      await cubit.charger();
      depot.erreurConsultation = null;

      expect(await resumesPendant(cubit.charger), ['chargement', 'aNoter']);
      expect(depot.consultations, hasLength(2));
    });

    test('déjà chargée, ou chargement en cours : aucune lecture de plus', () async {
      depot.consultationRetenue = Completer<void>();
      final premier = cubit.charger();
      await cubit.charger();
      depot.consultationRetenue!.complete();
      await premier;
      await cubit.charger();

      expect(depot.consultations, hasLength(1));
      expect(_resume(cubit.state), 'aNoter');
    });

    test('erreur inattendue (pas une Failure) : signalée à l’observateur, échec inconnu', () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);
      depot.erreurConsultation = StateError('bogue');

      expect(await resumesPendant(observe.charger, de: observe), ['chargement', 'échec inconnue']);
      expect(observateur.erreurs, [isA<StateError>()]);
    });

    test('échec attendu (Failure) : rien n’est signalé à l’observateur', () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);
      depot.erreurConsultation = const ForbiddenFailure();

      await observe.charger();

      expect(observateur.erreurs, isEmpty);
    });

    for (final (nom, erreur) in [('réussie', null), ('en échec', const NetworkFailure())]) {
      test('feuille fermée pendant une lecture $nom : ni émission ni erreur', () async {
        final observateur = _ObservateurErreurs();
        final observe = cubitObserve(observateur);
        depot
          ..consultationRetenue = Completer<void>()
          ..erreurConsultation = erreur;
        final chargement = observe.charger();
        await observe.close();

        depot.consultationRetenue!.complete();
        await chargement;

        expect(_resume(observe.state), 'chargement');
        expect(observateur.erreurs, isEmpty);
      });
    }
  });

  group('noter', () {
    test('succès : envoi en cours, puis la revue rendue par le serveur (en attente)', () async {
      await cubit.charger();

      late ResultatNotation resultat;
      expect(await resumesPendant(() async => resultat = await cubit.noter(saisie)), [
        'aNoter [envoi]',
        'enAttente donnée 4',
      ]);
      expect(resultat, const NotationEnregistree());
      expect(depot.notations, [(demandeId: idDemandeExemple, saisie: saisie)]);
      // La revue affichée est celle de la réponse : aucune relecture.
      expect(depot.consultations, hasLength(1));
    });

    test('seconde note : les deux notes révélées dans la réponse', () async {
      depot.noteCacheeDeLAutre = noteExemple(note: 2);
      await cubit.charger();

      expect(await resumesPendant(() => cubit.noter(saisie)), ['aNoter [envoi]', 'revelee donnée 4 reçue 2']);
    });

    group('409 : le serveur fait autorité, la revue est relue', () {
      test('déjà notée ailleurs : motif du serveur rendu, revue relue affichée', () async {
        await cubit.charger();
        depot
          ..erreurNotation = const ConflictFailure('Vous avez déjà évalué cette demande')
          ..revue = revueEnAttente(noteDonnee: noteExemple(note: 2));

        late ResultatNotation resultat;
        expect(await resumesPendant(() async => resultat = await cubit.noter(saisie)), [
          'aNoter [envoi]',
          'enAttente donnée 2',
        ]);
        expect(resultat, const NotationRefusee('Vous avez déjà évalué cette demande'));
        expect(depot.consultations, hasLength(2));
      });

      test('délai écoulé : revue close affichée, plus de formulaire', () async {
        await cubit.charger();
        depot
          ..erreurNotation = const ConflictFailure('Le délai d\'évaluation de cette demande est écoulé')
          ..revue = revueClose();

        final resultat = await cubit.noter(saisie);

        expect(resultat, const NotationRefusee('Le délai d\'évaluation de cette demande est écoulé'));
        expect(_resume(cubit.state), 'close');
        expect((cubit.state as RevueChargee).revue.peutNoter, isFalse);
      });

      test('sans motif lisible : refus sans motif', () async {
        await cubit.charger();
        depot
          ..erreurNotation = const ConflictFailure()
          ..revue = revueClose();

        expect(await cubit.noter(saisie), const NotationRefusee(null));
      });

      test('relecture impossible : la revue affichée reste, le refus est rendu', () async {
        await cubit.charger();
        depot
          ..erreurNotation = const ConflictFailure('Vous avez déjà évalué cette demande')
          ..erreurConsultation = const NetworkFailure();

        late ResultatNotation resultat;
        expect(await resumesPendant(() async => resultat = await cubit.noter(saisie)), ['aNoter [envoi]', 'aNoter']);
        expect(resultat, const NotationRefusee('Vous avez déjà évalué cette demande'));
      });

      test('relecture en erreur inattendue : signalée à l’observateur, la revue affichée reste', () async {
        final observateur = _ObservateurErreurs();
        final observe = cubitObserve(observateur);
        await observe.charger();
        depot
          ..erreurNotation = const ConflictFailure('Vous avez déjà évalué cette demande')
          ..erreurConsultation = StateError('bogue');

        expect(await observe.noter(saisie), const NotationRefusee('Vous avez déjà évalué cette demande'));
        expect(_resume(observe.state), 'aNoter');
        expect(observateur.erreurs, [isA<StateError>()]);
      });
    });

    for (final (nom, erreur, attendu) in [
      ('hors ligne', const NetworkFailure(), const NotationEchouee(CauseEchecNotation.horsLigne)),
      (
        'saisie refusée (400), avec motif',
        const ValidationFailure('La note doit être comprise entre 1 et 5'),
        const NotationEchouee(CauseEchecNotation.saisieRefusee, motif: 'La note doit être comprise entre 1 et 5'),
      ),
      (
        'saisie refusée (400), sans motif',
        const ValidationFailure(),
        const NotationEchouee(CauseEchecNotation.saisieRefusee),
      ),
      ('demande d’autrui (403)', const ForbiddenFailure(), const NotationEchouee(CauseEchecNotation.inaccessible)),
      (
        'demande inconnue (404)',
        const NotFoundFailure('Demande introuvable'),
        const NotationEchouee(CauseEchecNotation.inaccessible),
      ),
      ('erreur du serveur', const ServerFailure('Réponse HTTP 500'), const NotationEchouee(CauseEchecNotation.inconnue)),
      ('session expirée (401)', const UnauthorizedFailure(), const NotationEchouee(CauseEchecNotation.inconnue)),
    ]) {
      test('échec $nom : la revue affichée reste à noter, sans relecture', () async {
        await cubit.charger();
        depot.erreurNotation = erreur;

        late ResultatNotation resultat;
        expect(await resumesPendant(() async => resultat = await cubit.noter(saisie)), ['aNoter [envoi]', 'aNoter']);
        expect(resultat, attendu);
        expect(depot.consultations, hasLength(1));
      });
    }

    test('erreur inattendue (pas une Failure) : signalée à l’observateur, échec inconnu', () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);
      await observe.charger();
      depot.erreurNotation = StateError('bogue');

      expect(await observe.noter(saisie), const NotationEchouee(CauseEchecNotation.inconnue));
      expect(_resume(observe.state), 'aNoter');
      expect(observateur.erreurs, [isA<StateError>()]);
    });

    test('échec attendu (Failure) : rien n’est signalé à l’observateur', () async {
      final observateur = _ObservateurErreurs();
      final observe = cubitObserve(observateur);
      await observe.charger();
      depot.erreurNotation = const NetworkFailure();

      await observe.noter(saisie);

      expect(observateur.erreurs, isEmpty);
    });

    group('ignorée (rien n’est envoyé)', () {
      test('revue pas encore chargée', () async {
        expect(await resumesPendant(() => cubit.noter(saisie)), isEmpty);
        expect(await cubit.noter(saisie), const NotationIgnoree());
        expect(depot.notations, isEmpty);
      });

      test('chargement en échec', () async {
        depot.erreurConsultation = const NetworkFailure();
        await cubit.charger();

        expect(await cubit.noter(saisie), const NotationIgnoree());
        expect(depot.notations, isEmpty);
      });

      for (final revue in [revueEnAttente(), revueRevelee(), revueClose(), revueNonEvaluable()]) {
        test('revue ${revue.statut.name} : le serveur n’accepte plus de note', () async {
          depot.revue = revue;
          await cubit.charger();

          expect(await resumesPendant(() => cubit.noter(saisie)), isEmpty);
          expect(depot.notations, isEmpty);
        });
      }

      test('envoi déjà en cours (double toucher) : une seule note envoyée', () async {
        await cubit.charger();
        depot.notationRetenue = Completer<void>();
        final premiere = cubit.noter(saisie);

        expect(await cubit.noter(saisie), const NotationIgnoree());

        depot.notationRetenue!.complete();
        expect(await premiere, const NotationEnregistree());
        expect(depot.notations, hasLength(1));
      });
    });

    for (final (nom, erreur) in [
      ('réussi', null),
      ('en échec', const NetworkFailure()),
      ('refusé (409)', const ConflictFailure('Vous avez déjà évalué cette demande')),
    ]) {
      test('feuille fermée pendant un envoi $nom : ni émission ni erreur, résultat ignoré', () async {
        final observateur = _ObservateurErreurs();
        final observe = cubitObserve(observateur);
        await observe.charger();
        depot
          ..notationRetenue = Completer<void>()
          ..erreurNotation = erreur;
        final envoi = observe.noter(saisie);
        await observe.close();

        depot.notationRetenue!.complete();

        expect(await envoi, const NotationIgnoree());
        expect(_resume(observe.state), 'aNoter [envoi]');
        expect(observateur.erreurs, isEmpty);
        expect(depot.consultations, hasLength(1), reason: 'aucune relecture pour une feuille fermée');
      });
    }
  });

  test('RevueChargee : égalité par revue et envoi en cours', () {
    expect(RevueChargee(revueANoter()), RevueChargee(revueANoter()));
    expect(RevueChargee(revueANoter()), isNot(RevueChargee(revueANoter(), envoiEnCours: true)));
    expect(RevueChargee(revueANoter()), isNot(RevueChargee(revueANoter(role: RoleRevue.prestataire))));
  });
}
