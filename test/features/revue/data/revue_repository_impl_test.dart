import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/revue/data/datasources/revue_remote_datasource.dart';
import 'package:kartier_mobile/features/revue/data/repositories/revue_repository_impl.dart';
import 'package:kartier_mobile/features/revue/domain/entities/revue_demande.dart';
import 'package:kartier_mobile/features/revue/domain/entities/saisie_revue.dart';

import '../../../helpers/fake_http_client_adapter.dart';
import '../fakes/reponses_backend_revue.dart';

// Pile réelle (Dio, datasource, modèle, repository) : seul le réseau est simulé.

const _chemin = '/demandes/$idDemandeRevue/review';

void main() {
  late FakeHttpClientAdapter adaptateur;
  late RevueRepositoryImpl depot;

  setUp(() {
    adaptateur = FakeHttpClientAdapter();
    depot = RevueRepositoryImpl(RevueRemoteDatasource(dioDeTest(adaptateur)));
  });

  Future<RevueDemande> consulterAvec(Object? corps) {
    adaptateur.repondre('GET', _chemin, corps: corps);
    return depot.consulter(idDemandeRevue);
  }

  final echeance = DateTime.utc(2026, 12, 23, 10);
  final saisie = SaisieRevue.valider(note: 4, commentaire: ' Bien ')!;

  group('GET /demandes/{id}/review', () {
    test('à noter : rôle, statut, échéance lue en UTC, aucune note', () async {
      final revue = await consulterAvec(revueBackend());

      expect(adaptateur.requetes.single.method, 'GET');
      expect(adaptateur.requetes.single.path, _chemin);
      expect(
        revue,
        RevueDemande(demandeId: idDemandeRevue, role: RoleRevue.client, statut: StatutRevue.aNoter, echeance: echeance),
      );
      expect(revue.echeance!.isUtc, isTrue);
      expect(revue.peutNoter, isTrue);
    });

    test('en attente : la note donnée, avec sa révélation prévue à l’échéance', () async {
      final revue = await consulterAvec(revueBackend(
        role: 'PRESTATAIRE',
        statut: 'EN_ATTENTE',
        noteDonnee: noteBackend(note: 5, commentaire: 'Client ponctuel', soumiseLe: '2026-12-21T08:00:00.5'),
      ));

      expect(
        revue,
        RevueDemande(
          demandeId: idDemandeRevue,
          role: RoleRevue.prestataire,
          statut: StatutRevue.enAttente,
          echeance: echeance,
          noteDonnee: NoteRevue(
            note: 5,
            commentaire: 'Client ponctuel',
            soumiseLe: DateTime.utc(2026, 12, 21, 8, 0, 0, 500),
            reveleeLe: echeance,
          ),
        ),
      );
      expect(revue.peutNoter, isFalse);
    });

    test('révélée : les deux notes, commentaire absent lu comme absent', () async {
      final revue = await consulterAvec(revueBackend(
        statut: 'REVELEE',
        noteDonnee: noteBackend(note: 4, commentaire: null, reveleeLe: '2026-12-21T09:00:00'),
        noteRecue: noteBackend(
          note: 2,
          commentaire: 'Absent au rendez-vous',
          soumiseLe: '2026-12-21T03:00:00',
          reveleeLe: '2026-12-21T09:00:00',
        ),
      ));

      expect(revue.statut, StatutRevue.revelee);
      expect(revue.noteDonnee!.note, 4);
      expect(revue.noteDonnee!.commentaire, isNull);
      expect(
        revue.noteRecue,
        NoteRevue(
          note: 2,
          commentaire: 'Absent au rendez-vous',
          soumiseLe: DateTime.utc(2026, 12, 21, 3),
          reveleeLe: DateTime.utc(2026, 12, 21, 9),
        ),
      );
    });

    test('révélée sans note du lecteur (l’autre a noté, le délai est écoulé)', () async {
      final revue = await consulterAvec(revueBackend(statut: 'REVELEE', noteRecue: noteBackend(note: 3)));

      expect(revue.noteDonnee, isNull);
      expect(revue.noteRecue!.note, 3);
    });

    test('close, avec ou sans note du lecteur', () async {
      expect((await consulterAvec(revueBackend(statut: 'CLOSE'))).statut, StatutRevue.close);
      final avecNote = await consulterAvec(revueBackend(statut: 'CLOSE', noteDonnee: noteBackend()));
      expect(avecNote.statut, StatutRevue.close);
      expect(avecNote.noteDonnee!.note, 4);
    });

    test('non évaluable : ni échéance ni note', () async {
      final revue = await consulterAvec(revueBackend(role: 'PRESTATAIRE', statut: 'NON_EVALUABLE', echeance: null));

      expect(
        revue,
        const RevueDemande(demandeId: idDemandeRevue, role: RoleRevue.prestataire, statut: StatutRevue.nonEvaluable),
      );
    });

    test('champ inconnu (ajout futur du serveur) : ignoré', () async {
      final revue = await consulterAvec({...revueBackend(), 'version': 2});

      expect(revue.statut, StatutRevue.aNoter);
    });

    group('réponse incohérente : ServerFailure, jamais une revue inventée', () {
      final cas = <String, Object?>{
        'corps qui n’est pas un objet': ['A_NOTER'],
        'corps absent': null,
        'statut inconnu': revueBackend(statut: 'EN_COURS'),
        'statut absent': {...revueBackend()}..remove('statut'),
        'rôle inconnu': revueBackend(role: 'ADMIN'),
        'demande d’une autre revue': revueBackend(demandeId: 'eeeeeeee-0000-0000-0000-000000000005'),
        'identifiant de demande vide': revueBackend(demandeId: ''),
        'échéance mal écrite': revueBackend(echeance: '23/12/2026 10:00'),
        'échéance impossible': revueBackend(echeance: '2026-02-30T10:00:00'),
        'à noter sans échéance': revueBackend(echeance: null),
        'à noter avec une note déjà donnée': revueBackend(noteDonnee: noteBackend()),
        'à noter avec une note reçue': revueBackend(noteRecue: noteBackend()),
        'en attente sans note donnée': revueBackend(statut: 'EN_ATTENTE'),
        'en attente avec une note reçue': revueBackend(
          statut: 'EN_ATTENTE',
          noteDonnee: noteBackend(),
          noteRecue: noteBackend(),
        ),
        'révélée sans note reçue': revueBackend(statut: 'REVELEE', noteDonnee: noteBackend()),
        'révélée sans échéance': revueBackend(statut: 'REVELEE', echeance: null, noteRecue: noteBackend()),
        'close sans échéance': revueBackend(statut: 'CLOSE', echeance: null),
        'close avec une note reçue': revueBackend(statut: 'CLOSE', noteRecue: noteBackend()),
        'note reçue sur une demande non évaluable': revueBackend(
          statut: 'NON_EVALUABLE',
          echeance: null,
          noteRecue: noteBackend(),
        ),
        'note qui n’est pas un objet': {...revueBackend(statut: 'EN_ATTENTE'), 'noteDonnee': 4},
        'note vide': revueBackend(statut: 'EN_ATTENTE', noteDonnee: {}),
        'note de 0': revueBackend(statut: 'EN_ATTENTE', noteDonnee: noteBackend(note: 0)),
        'note de 6': revueBackend(statut: 'EN_ATTENTE', noteDonnee: noteBackend(note: 6)),
        'note décimale': revueBackend(statut: 'EN_ATTENTE', noteDonnee: {...noteBackend(), 'note': 4.5}),
        'note en texte': revueBackend(statut: 'EN_ATTENTE', noteDonnee: {...noteBackend(), 'note': '4'}),
        'commentaire qui n’est pas un texte': revueBackend(
          statut: 'EN_ATTENTE',
          noteDonnee: {...noteBackend(), 'commentaire': 42},
        ),
        'date de soumission absente': revueBackend(
          statut: 'EN_ATTENTE',
          noteDonnee: {...noteBackend()}..remove('soumiseLe'),
        ),
        'date de révélation mal écrite': revueBackend(
          statut: 'REVELEE',
          noteRecue: noteBackend(reveleeLe: 'demain'),
        ),
      };
      for (final MapEntry(key: nom, value: corps) in cas.entries) {
        test(nom, () async {
          await expectLater(consulterAvec(corps), throwsA(isA<ServerFailure>()));
        });
      }
    });

    test('hors ligne : NetworkFailure', () async {
      adaptateur.couperReseau('GET', _chemin);

      await expectLater(depot.consulter(idDemandeRevue), throwsA(const NetworkFailure()));
    });

    test('demande d’autrui (403) : ForbiddenFailure', () async {
      adaptateur.repondre('GET', _chemin,
          statut: 403, corps: erreurBackend(403, 'Vous ne participez pas à cette demande'));

      await expectLater(depot.consulter(idDemandeRevue), throwsA(const ForbiddenFailure()));
    });

    test('demande inconnue (404) : NotFoundFailure', () async {
      adaptateur.repondre('GET', _chemin, statut: 404, corps: erreurBackend(404, 'Demande introuvable'));

      await expectLater(depot.consulter(idDemandeRevue), throwsA(isA<NotFoundFailure>()));
    });

    test('erreur du serveur (500) : ServerFailure', () async {
      adaptateur.repondre('GET', _chemin, statut: 500, corps: erreurBackend(500, 'Une erreur interne est survenue'));

      await expectLater(depot.consulter(idDemandeRevue), throwsA(isA<ServerFailure>()));
    });
  });

  group('POST /demandes/{id}/review', () {
    test('envoie la note et le commentaire nettoyé, jamais l’évalué ; rend la revue après la note', () async {
      adaptateur.repondre('POST', _chemin,
          statut: 201, corps: revueBackend(statut: 'EN_ATTENTE', noteDonnee: noteBackend(note: 4, commentaire: 'Bien')));

      final revue = await depot.noter(idDemandeRevue, saisie);

      final requete = adaptateur.derniere('POST', _chemin);
      expect(requete.data, {'note': 4, 'commentaire': 'Bien'});
      expect(revue.statut, StatutRevue.enAttente);
      expect(revue.noteDonnee!.note, 4);
    });

    test('sans commentaire : le champ n’est pas envoyé', () async {
      adaptateur.repondre('POST', _chemin, statut: 201, corps: revueBackend(statut: 'EN_ATTENTE', noteDonnee: noteBackend()));

      await depot.noter(idDemandeRevue, SaisieRevue.valider(note: 5, commentaire: '   ')!);

      expect(adaptateur.derniere('POST', _chemin).data, {'note': 5});
    });

    test('seconde note : les deux notes révélées dans la réponse', () async {
      adaptateur.repondre('POST', _chemin,
          statut: 201,
          corps: revueBackend(
            statut: 'REVELEE',
            noteDonnee: noteBackend(reveleeLe: '2026-12-22T11:00:00'),
            noteRecue: noteBackend(note: 5, reveleeLe: '2026-12-22T11:00:00'),
          ));

      final revue = await depot.noter(idDemandeRevue, saisie);

      expect(revue.statut, StatutRevue.revelee);
      expect(revue.noteRecue!.note, 5);
    });

    for (final motif in [
      'La demande n\'est pas terminée : elle ne peut pas encore être évaluée',
      'Vous avez déjà évalué cette demande',
      'Le délai d\'évaluation de cette demande est écoulé',
      'Cette demande n\'a pas d\'autre participant à évaluer',
    ]) {
      test('409 « $motif » : ConflictFailure avec le motif', () async {
        adaptateur.repondre('POST', _chemin, statut: 409, corps: erreurBackend(409, motif));

        await expectLater(depot.noter(idDemandeRevue, saisie), throwsA(ConflictFailure(motif)));
      });
    }

    test('400 : ValidationFailure avec le motif', () async {
      adaptateur.repondre('POST', _chemin,
          statut: 400, corps: erreurBackend(400, 'Le commentaire ne peut pas dépasser 500 caractères'));

      await expectLater(
        depot.noter(idDemandeRevue, saisie),
        throwsA(const ValidationFailure('Le commentaire ne peut pas dépasser 500 caractères')),
      );
    });

    test('403 : ForbiddenFailure ; 404 : NotFoundFailure ; hors ligne : NetworkFailure', () async {
      adaptateur.repondre('POST', _chemin, statut: 403, corps: erreurBackend(403, 'Vous ne participez pas à cette demande'));
      await expectLater(depot.noter(idDemandeRevue, saisie), throwsA(const ForbiddenFailure()));

      adaptateur.repondre('POST', _chemin, statut: 404, corps: erreurBackend(404, 'Demande introuvable'));
      await expectLater(depot.noter(idDemandeRevue, saisie), throwsA(isA<NotFoundFailure>()));

      adaptateur.couperReseau('POST', _chemin);
      await expectLater(depot.noter(idDemandeRevue, saisie), throwsA(const NetworkFailure()));
    });

    test('réponse incohérente après la note : ServerFailure', () async {
      adaptateur.repondre('POST', _chemin, statut: 201, corps: revueBackend(statut: 'EN_ATTENTE'));

      await expectLater(depot.noter(idDemandeRevue, saisie), throwsA(isA<ServerFailure>()));
    });
  });
}
