import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/chat/domain/entities/conversation.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/ouverture_conversation_cubit.dart';

import '../../../helpers/etats_emis.dart';
import '../fakes/fake_ouverture_conversation.dart';

/// Relève les erreurs signalées par le cubit (`addError`) : une anomalie ne doit jamais passer en
/// silence, un échec attendu (Failure) ne doit jamais y figurer.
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

void main() {
  late FakeChatRepositoryOuverture depot;
  late _Observateur observateur;
  late List<Conversation> affichees;

  /// Retour de l'utilisateur depuis la conversation affichée : tant qu'il n'est pas complété, la
  /// conversation est à l'écran. Nul : retour immédiat.
  Completer<void>? retourConversation;

  /// Levée par l'affichage quand elle n'est pas nulle (navigation impossible).
  Object? erreurAffichage;

  late OuvertureConversationCubit cubit;

  setUp(() {
    // L'observateur est capturé à la construction du cubit : le poser avant.
    observateur = _Observateur();
    Bloc.observer = observateur;
    depot = FakeChatRepositoryOuverture();
    affichees = [];
    retourConversation = null;
    erreurAffichage = null;
    cubit = OuvertureConversationCubit(depot, afficher: (conversation) async {
      affichees.add(conversation);
      final erreur = erreurAffichage;
      if (erreur != null) throw erreur;
      final retour = retourConversation;
      if (retour != null) await retour.future;
    });
  });

  tearDown(() async {
    await cubit.close();
    Bloc.observer = const _ObservateurNeutre();
  });

  test('au départ : libre, « Contacter » disponible', () {
    expect(cubit.state, const OuvertureLibre());
  });

  group('ouverture réussie', () {
    test('demande au serveur la conversation avec CE prestataire, sans demande rattachée, puis l’affiche',
        () async {
      final resultat = await cubit.contacter('p-1');

      expect(depot.ouvertures, [(prestataireId: 'p-1', demandeId: null)]);
      expect(affichees, [same(depot.reponseOuverture)]);
      expect(resultat, isA<OuvertureReussie>().having((r) => r.conversation, 'conversation', same(depot.reponseOuverture)));
      expect(observateur.erreurs, isEmpty);
    });

    test('états émis : exactement « en cours », puis « libre » au retour de la conversation', () async {
      final etats = await etatsEmisPendant(cubit, () => cubit.contacter('p-1'));

      expect(etats, const [OuvertureEnCours(), OuvertureLibre()]);
    });

    test('reste « en cours » pendant la demande ET tant que la conversation est à l’écran', () async {
      depot.ouvertureRetenue = Completer<void>();
      retourConversation = Completer<void>();

      final ouverture = cubit.contacter('p-1');
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state, const OuvertureEnCours());
      expect(affichees, isEmpty, reason: 'rien n’est affiché avant la réponse du serveur');

      depot.ouvertureRetenue!.complete();
      await Future<void>.delayed(Duration.zero);
      expect(affichees, hasLength(1));
      expect(cubit.state, const OuvertureEnCours(), reason: 'la conversation est à l’écran');

      retourConversation!.complete();
      final resultat = await ouverture;
      expect(cubit.state, const OuvertureLibre());
      expect(resultat, isA<OuvertureReussie>());
    });

    test('au retour, un nouvel appui redemande la conversation : le serveur rend la même', () async {
      await cubit.contacter('p-1');
      await cubit.contacter('p-1');

      expect(depot.ouvertures, hasLength(2));
      expect(affichees.map((c) => c.id), [idConversationOuverte, idConversationOuverte]);
    });
  });

  group('une seule ouverture à la fois (double appui)', () {
    test('second appui pendant la demande : ignoré, une seule demande, un seul affichage', () async {
      depot.ouvertureRetenue = Completer<void>();

      final premier = cubit.contacter('p-1');
      final second = await cubit.contacter('p-1');
      depot.ouvertureRetenue!.complete();
      final resultatPremier = await premier;

      expect(second, const OuvertureIgnoree());
      expect(resultatPremier, isA<OuvertureReussie>());
      expect(depot.ouvertures, hasLength(1));
      expect(affichees, hasLength(1));
    });

    test('second appui pendant que la conversation est à l’écran : ignoré', () async {
      retourConversation = Completer<void>();

      final premier = cubit.contacter('p-1');
      await Future<void>.delayed(Duration.zero);
      expect(affichees, hasLength(1));

      expect(await cubit.contacter('p-1'), const OuvertureIgnoree());
      retourConversation!.complete();
      await premier;

      expect(depot.ouvertures, hasLength(1));
      expect(affichees, hasLength(1));
    });

    test('un appui ignoré n’émet aucun état', () async {
      depot.ouvertureRetenue = Completer<void>();
      final premier = cubit.contacter('p-1');
      await Future<void>.delayed(Duration.zero);

      final etats = await etatsEmisPendant(cubit, () => cubit.contacter('p-1'));
      depot.ouvertureRetenue!.complete();
      await premier;

      expect(etats, isEmpty);
    });
  });

  group('échecs : typés, annoncés, « Contacter » de nouveau disponible', () {
    const horsLigne = 'Pas de connexion internet. Vérifiez votre connexion, puis réessayez.';
    const accesRefuse = 'Accès refusé. Reconnectez-vous, puis réessayez.';
    const refusSansMotif = 'Le serveur a refusé d’ouvrir cette conversation.';
    const introuvable = 'Ce prestataire est introuvable.';
    const inconnue = 'Impossible d’ouvrir la conversation pour le moment. Réessayez.';

    for (final (echec, attendu, message) in <(Failure, OuvertureEchouee, String)>[
      (const NetworkFailure(), const OuvertureEchouee(CauseEchecOuverture.horsLigne), horsLigne),
      (const UnauthorizedFailure(), const OuvertureEchouee(CauseEchecOuverture.accesRefuse), accesRefuse),
      (const ForbiddenFailure(), const OuvertureEchouee(CauseEchecOuverture.accesRefuse), accesRefuse),
      (const NotFoundFailure('Ressource introuvable'), const OuvertureEchouee(CauseEchecOuverture.introuvable),
          introuvable),
      (
        const ValidationFailure('Un prestataire ne peut pas se contacter lui-même.'),
        const OuvertureEchouee(CauseEchecOuverture.refusMotive,
            motif: 'Un prestataire ne peut pas se contacter lui-même.'),
        'Un prestataire ne peut pas se contacter lui-même.',
      ),
      (const ConflictFailure(), const OuvertureEchouee(CauseEchecOuverture.refusMotive), refusSansMotif),
      (const ServerFailure('Réponse HTTP 500'), const OuvertureEchouee(CauseEchecOuverture.inconnue), inconnue),
    ]) {
      test('${echec.runtimeType} → ${attendu.cause.name} : « $message »', () async {
        depot.erreurOuverture = echec;

        final etats = <OuvertureConversationState>[];
        late ResultatOuverture resultat;
        etats.addAll(await etatsEmisPendant(cubit, () async => resultat = await cubit.contacter('p-1')));

        expect(resultat, attendu);
        expect((resultat as OuvertureEchouee).message, message);
        expect(etats, const [OuvertureEnCours(), OuvertureLibre()]);
        expect(affichees, isEmpty);
        expect(observateur.erreurs, isEmpty, reason: 'un échec attendu n’est pas une anomalie');
      });
    }

    test('motif du serveur seulement pour un refus motivé : jamais le texte d’une autre Failure', () async {
      depot.erreurOuverture = const NotFoundFailure('Utilisateur 42 introuvable');

      final resultat = await cubit.contacter('p-1') as OuvertureEchouee;

      expect(resultat.motif, isNull);
      expect(resultat.message, introuvable);
    });

    test('anomalie (erreur qui n’est pas une Failure) : signalée à l’observateur, annoncée sans détail', () async {
      final anomalie = StateError('réponse illisible');
      depot.erreurOuverture = anomalie;

      final resultat = await cubit.contacter('p-1');

      expect(resultat, const OuvertureEchouee(CauseEchecOuverture.inconnue));
      expect((resultat as OuvertureEchouee).message, inconnue);
      expect(observateur.erreurs, [same(anomalie)]);
      expect(cubit.state, const OuvertureLibre());
    });

    test('après un échec, un nouvel appui redemande et peut réussir', () async {
      depot.erreurOuverture = const NetworkFailure();
      await cubit.contacter('p-1');
      depot.erreurOuverture = null;

      final resultat = await cubit.contacter('p-1');

      expect(resultat, isA<OuvertureReussie>());
      expect(depot.ouvertures, hasLength(2));
      expect(affichees, hasLength(1));
    });

    test('affichage impossible (navigation en échec) : anomalie signalée, échec annoncé, de nouveau libre',
        () async {
      final panne = StateError('navigation impossible');
      erreurAffichage = panne;

      final resultat = await cubit.contacter('p-1');

      expect(resultat, const OuvertureEchouee(CauseEchecOuverture.inconnue));
      expect(observateur.erreurs, [same(panne)]);
      expect(cubit.state, const OuvertureLibre());
    });
  });

  group('écran fermé en cours de route', () {
    test('fermé pendant la demande, réponse ensuite : rien n’est affiché, rien n’est émis', () async {
      depot.ouvertureRetenue = Completer<void>();
      final ouverture = cubit.contacter('p-1');
      await Future<void>.delayed(Duration.zero);

      await cubit.close();
      depot.ouvertureRetenue!.complete();

      expect(await ouverture, const OuvertureIgnoree());
      expect(affichees, isEmpty);
      expect(observateur.erreurs, isEmpty, reason: 'aucun emit après la fermeture');
    });

    test('fermé pendant la demande, échec ensuite : rien n’est émis, rien à annoncer', () async {
      depot.ouvertureRetenue = Completer<void>();
      depot.erreurOuverture = const NetworkFailure();
      final ouverture = cubit.contacter('p-1');
      await Future<void>.delayed(Duration.zero);

      await cubit.close();
      depot.ouvertureRetenue!.complete();

      expect(await ouverture, const OuvertureIgnoree());
      expect(observateur.erreurs, isEmpty);
    });

    test('fermé pendant que la conversation est à l’écran : rien n’est émis au retour', () async {
      retourConversation = Completer<void>();
      final ouverture = cubit.contacter('p-1');
      await Future<void>.delayed(Duration.zero);

      await cubit.close();
      retourConversation!.complete();

      expect(await ouverture, isA<OuvertureReussie>());
      expect(observateur.erreurs, isEmpty);
    });
  });
}
