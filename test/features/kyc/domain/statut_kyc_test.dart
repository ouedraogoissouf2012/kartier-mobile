import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/dossier_kyc.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/format_piece_identite.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/statut_kyc.dart';

void main() {
  group('StatutKyc.permetSoumission (règle du backend : StatutKyc.permetSoumission)', () {
    for (final (statut, attendu) in [
      (StatutKyc.nonSoumis, true),
      (StatutKyc.refusee, true),
      (StatutKyc.enAttente, false),
      (StatutKyc.validee, false),
    ]) {
      test('$statut : ${attendu ? 'une pièce peut être envoyée' : 'aucun envoi possible'}', () {
        expect(statut.permetSoumission, attendu);
      });
    }
  });

  group('FormatPieceIdentite', () {
    test('type MIME et extension de chaque format accepté par le serveur', () {
      expect(
        [for (final format in FormatPieceIdentite.values) '${format.name} ${format.typeMime} .${format.extension}'],
        ['jpeg image/jpeg .jpg', 'png image/png .png', 'pdf application/pdf .pdf'],
      );
    });
  });

  group('DossierKyc', () {
    test('rien soumis : statut seul, aucune pièce ni décision', () {
      const dossier = DossierKyc.nonSoumis();

      expect(dossier.statut, StatutKyc.nonSoumis);
      expect([dossier.formatPiece, dossier.soumisLe, dossier.decideLe, dossier.motifRefus], everyElement(isNull));
      expect(dossier.permetSoumission, isTrue);
    });

    test('permetSoumission suit le statut', () {
      final soumisLe = DateTime.utc(2026, 12, 24, 10);
      final refuse = DossierKyc(
        statut: StatutKyc.refusee,
        formatPiece: FormatPieceIdentite.jpeg,
        soumisLe: soumisLe,
        decideLe: soumisLe.add(const Duration(hours: 3)),
        motifRefus: 'Photo floue',
      );
      final enAttente = DossierKyc(statut: StatutKyc.enAttente, formatPiece: FormatPieceIdentite.png, soumisLe: soumisLe);

      expect(refuse.permetSoumission, isTrue);
      expect(enAttente.permetSoumission, isFalse);
    });

    test('égalité par valeur, motif et dates compris', () {
      final soumisLe = DateTime.utc(2026, 12, 24, 10);
      DossierKyc refuse(String motif) => DossierKyc(
            statut: StatutKyc.refusee,
            formatPiece: FormatPieceIdentite.jpeg,
            soumisLe: soumisLe,
            decideLe: soumisLe,
            motifRefus: motif,
          );

      expect(refuse('Photo floue'), refuse('Photo floue'));
      expect(refuse('Photo floue'), isNot(refuse('Pièce expirée')));
    });
  });
}
