import '../../../../core/network/date_serveur.dart';
import '../../domain/entities/dossier_kyc.dart';
import '../../domain/entities/format_piece_identite.dart';
import '../../domain/entities/statut_kyc.dart';

/// Décodage de `StatutKycResponse` (kartier-backend, `GET /prestataires/kyc` et réponse de
/// `POST /prestataires/kyc/submit`).
///
/// La réponse est validée plutôt que lue par transtypages : un dossier n'est jamais inventé ni
/// complété par défaut. Un statut ou un format inconnu, une date mal écrite, ou une combinaison que
/// le serveur ne produit pas (en attente sans date d'envoi, refusé sans motif…) lèvent une
/// [FormatException] : l'écran proposerait sinon un envoi que le serveur refuserait, ou décrirait un
/// état qui n'existe pas.
///
/// Seule tolérance : un champ inconnu (ajouté plus tard au serveur) est ignoré.
abstract final class DossierKycModel {
  static DossierKyc depuisJson(Object? corps) {
    if (corps is! Map<String, dynamic>) throw const FormatException('dossier KYC : objet JSON attendu');
    final statut = _statut(corps['statut']);
    final dossier = DossierKyc(
      statut: statut,
      formatPiece: _format(corps['typeDocument']),
      soumisLe: _date(corps['soumisLe']),
      decideLe: _date(corps['decideLe']),
      motifRefus: _texte(corps['motifRefus']),
    );
    _verifierCoherence(dossier);
    return dossier;
  }

  static StatutKyc _statut(Object? brut) => switch (brut) {
        'NOT_SUBMITTED' => StatutKyc.nonSoumis,
        'PENDING' => StatutKyc.enAttente,
        'APPROVED' => StatutKyc.validee,
        'REJECTED' => StatutKyc.refusee,
        _ => throw FormatException('dossier KYC : statut inconnu : $brut'),
      };

  static FormatPieceIdentite? _format(Object? brut) => switch (brut) {
        null => null,
        'JPEG' => FormatPieceIdentite.jpeg,
        'PNG' => FormatPieceIdentite.png,
        'PDF' => FormatPieceIdentite.pdf,
        _ => throw FormatException('dossier KYC : format inconnu : $brut'),
      };

  static DateTime? _date(Object? brut) => brut == null ? null : dateDuServeur(brut);

  static String? _texte(Object? brut) {
    if (brut == null || brut is String) return brut as String?;
    throw FormatException('dossier KYC : motif texte attendu, reçu $brut');
  }

  /// Combinaisons produites par le serveur (`DossierKyc` du backend) : rien soumis, rien d'autre ;
  /// une pièce envoyée a un format et une date d'envoi ; seule une décision a une date de décision ;
  /// seul un refus a un motif, jamais vide.
  static void _verifierCoherence(DossierKyc dossier) {
    final statut = dossier.statut;
    final soumis = statut != StatutKyc.nonSoumis;
    final decide = statut == StatutKyc.validee || statut == StatutKyc.refusee;
    final refuse = statut == StatutKyc.refusee;
    if ((dossier.formatPiece != null) != soumis) {
      throw FormatException('dossier KYC $statut ${soumis ? 'sans' : 'avec un'} format de pièce');
    }
    if ((dossier.soumisLe != null) != soumis) {
      throw FormatException('dossier KYC $statut ${soumis ? 'sans' : 'avec une'} date d’envoi');
    }
    if ((dossier.decideLe != null) != decide) {
      throw FormatException('dossier KYC $statut ${decide ? 'sans' : 'avec une'} date de décision');
    }
    final motif = dossier.motifRefus;
    if ((motif != null) != refuse) {
      throw FormatException('dossier KYC $statut ${refuse ? 'sans' : 'avec un'} motif de refus');
    }
    if (motif != null && motif.trim().isEmpty) {
      throw const FormatException('dossier KYC refusé avec un motif vide');
    }
  }
}
