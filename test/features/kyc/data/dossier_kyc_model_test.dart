import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/kyc/data/models/dossier_kyc_model.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/dossier_kyc.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/format_piece_identite.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/statut_kyc.dart';

import '../fakes/reponses_backend_kyc.dart';

void main() {
  final soumisLe = DateTime.utc(2026, 12, 24, 10, 15, 30);
  final decideLe = DateTime.utc(2026, 12, 24, 13, 15, 30, 123, 456);

  group('statuts produits par le serveur', () {
    test('NOT_SUBMITTED : rien d’autre', () {
      expect(DossierKycModel.depuisJson(dossierNonSoumisBackend()), const DossierKyc.nonSoumis());
    });

    test('PENDING : format et date d’envoi, lue en UTC', () {
      final dossier = DossierKycModel.depuisJson(dossierEnAttenteBackend(typeDocument: 'PNG'));

      expect(
        dossier,
        DossierKyc(statut: StatutKyc.enAttente, formatPiece: FormatPieceIdentite.png, soumisLe: soumisLe),
      );
      expect(dossier.soumisLe!.isUtc, isTrue);
    });

    test('APPROVED : date de décision, sans motif', () {
      expect(
        DossierKycModel.depuisJson(dossierValideBackend()),
        DossierKyc(
          statut: StatutKyc.validee,
          formatPiece: FormatPieceIdentite.jpeg,
          soumisLe: soumisLe,
          decideLe: decideLe,
        ),
      );
    });

    test('REJECTED : motif repris tel que l’administrateur l’a écrit', () {
      expect(
        DossierKycModel.depuisJson(dossierRefuseBackend(motif: 'Pièce expirée\nMerci d’envoyer une CNI valide')),
        DossierKyc(
          statut: StatutKyc.refusee,
          formatPiece: FormatPieceIdentite.png,
          soumisLe: soumisLe,
          decideLe: decideLe,
          motifRefus: 'Pièce expirée\nMerci d’envoyer une CNI valide',
        ),
      );
    });

    test('format PDF reconnu', () {
      expect(
        DossierKycModel.depuisJson(dossierEnAttenteBackend(typeDocument: 'PDF')).formatPiece,
        FormatPieceIdentite.pdf,
      );
    });

    test('champ inconnu (ajouté plus tard au serveur) : ignoré', () {
      expect(
        DossierKycModel.depuisJson({...dossierNonSoumisBackend(), 'niveau': 'BRONZE'}),
        const DossierKyc.nonSoumis(),
      );
    });
  });

  group('réponse incohérente : FormatException, jamais un dossier inventé', () {
    for (final (cas, corps) in <(String, Object?)>[
      ('corps absent', null),
      ('liste au lieu d’un objet', [dossierNonSoumisBackend()]),
      ('statut absent', <String, Object?>{'typeDocument': null}),
      ('statut inconnu', dossierBackend(statut: 'EXPIRED')),
      ('statut en minuscules', dossierBackend(statut: 'pending', typeDocument: 'JPEG', soumisLe: soumisLeBackend)),
      ('format inconnu', dossierBackend(statut: 'PENDING', typeDocument: 'GIF', soumisLe: soumisLeBackend)),
      ('rien soumis avec un format inconnu', dossierBackend(typeDocument: 'GIF')),
      ('date mal écrite', dossierBackend(statut: 'PENDING', typeDocument: 'JPEG', soumisLe: '24/12/2026')),
      ('motif qui n’est pas un texte', {...dossierRefuseBackend(), 'motifRefus': 42}),
      // Combinaisons que le serveur ne produit pas (DossierKyc du backend : soumettre, decider).
      ('rien soumis mais un format', dossierBackend(typeDocument: 'JPEG')),
      ('rien soumis mais une date d’envoi', dossierBackend(soumisLe: soumisLeBackend)),
      ('en attente sans format', dossierBackend(statut: 'PENDING', soumisLe: soumisLeBackend)),
      ('en attente sans date d’envoi', dossierBackend(statut: 'PENDING', typeDocument: 'JPEG')),
      ('en attente déjà décidé', {...dossierEnAttenteBackend(), 'decideLe': decideLeBackend}),
      ('en attente avec un motif', {...dossierEnAttenteBackend(), 'motifRefus': 'Photo floue'}),
      ('validé sans date de décision', {...dossierValideBackend(), 'decideLe': null}),
      ('validé avec un motif de refus', {...dossierValideBackend(), 'motifRefus': 'Photo floue'}),
      ('refusé sans motif', {...dossierRefuseBackend(), 'motifRefus': null}),
      ('refusé avec un motif vide', dossierRefuseBackend(motif: '  ')),
      ('refusé sans date de décision', {...dossierRefuseBackend(), 'decideLe': null}),
      ('refusé sans date d’envoi', {...dossierRefuseBackend(), 'soumisLe': null}),
    ]) {
      test(cas, () {
        expect(() => DossierKycModel.depuisJson(corps), throwsFormatException);
      });
    }
  });
}
