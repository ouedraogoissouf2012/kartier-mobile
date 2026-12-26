import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/chat/domain/entities/envoi_message.dart';

import '../fakes/envois_exemples.dart';

void main() {
  group('JSON', () {
    test('aller-retour fidèle, tous champs remplis', () {
      final envoi = envoiDeTest('a',
          ordre: 7,
          etat: EtatEnvoi.refuse,
          motifRefus: 'Accès refusé à cette conversation',
          dejaVus: {'m1', 'm2'});

      expect(EnvoiMessage.depuisJson(envoi.versJson()), envoi);
    });

    test('date écrite en UTC, relue en UTC', () {
      final envoi = envoiDeTest('a');

      expect(envoi.versJson()['creeLe'], '2026-12-26T09:00:01.000Z');
      expect(EnvoiMessage.depuisJson(envoi.versJson()).creeLe.isUtc, isTrue);
    });

    for (final (cas, modifier) in <(String, void Function(Map<String, Object?>))>[
      ('identifiant absent', (j) => j.remove('idLocal')),
      ('texte d’un autre type', (j) => j['contenu'] = 42),
      ('date illisible', (j) => j['creeLe'] = 'hier'),
      ('état inconnu', (j) => j['etat'] = 'envole'),
      ('ordre non entier', (j) => j['ordre'] = '1'),
      ('identifiants déjà vus non textuels', (j) => j['dejaVus'] = [1]),
      ('motif d’un autre type', (j) => j['motifRefus'] = 3),
    ]) {
      test('$cas : FormatException (entrée écartée plutôt que mal relue)', () {
        final json = Map<String, Object?>.of(envoiDeTest('a').versJson());
        modifier(json);

        expect(() => EnvoiMessage.depuisJson(json), throwsFormatException);
      });
    }

    test('pas un objet : FormatException', () {
      expect(() => EnvoiMessage.depuisJson(['a']), throwsFormatException);
    });
  });

  group('copyWith', () {
    test('change l’état, garde le reste', () {
      final envoi = envoiDeTest('a', dejaVus: {'m1'});

      final suivant = envoi.copyWith(etat: EtatEnvoi.enCours);

      expect(suivant.etat, EtatEnvoi.enCours);
      expect(suivant.idLocal, 'a');
      expect(suivant.dejaVus, {'m1'});
      expect(suivant.creeLe, envoi.creeLe);
    });

    test('le motif de refus ne survit pas à la sortie de l’état « refusé »', () {
      final refuse = envoiDeTest('a').copyWith(etat: EtatEnvoi.refuse, motifRefus: 'non');

      expect(refuse.motifRefus, 'non');
      expect(refuse.copyWith(etat: EtatEnvoi.aEnvoyer).motifRefus, isNull);
    });
  });

  test('renvoi et abandon permis selon l’état', () {
    expect(
      {for (final e in EtatEnvoi.values) e: (envoiDeTest('a', etat: e).peutEtreRenvoye, envoiDeTest('a', etat: e).peutEtreAbandonne)},
      {
        EtatEnvoi.aEnvoyer: (true, true),
        EtatEnvoi.enCours: (false, false),
        EtatEnvoi.nonConfirme: (true, true),
        EtatEnvoi.refuse: (false, true),
      },
    );
  });
}
