import 'package:equatable/equatable.dart';

import 'format_piece_identite.dart';
import 'statut_kyc.dart';

/// Dossier de vérification d'identité tel que le serveur le montre à son prestataire
/// (`GET /prestataires/kyc`) : statut, format de la pièce envoyée, dates et motif d'un refus. Ni la
/// pièce elle-même ni l'administrateur qui a décidé n'y figurent.
///
/// Les dates sont des instants en UTC (`dateDuServeur`).
class DossierKyc extends Equatable {
  const DossierKyc({
    required this.statut,
    this.formatPiece,
    this.soumisLe,
    this.decideLe,
    this.motifRefus,
  });

  /// Aucune pièce envoyée.
  const DossierKyc.nonSoumis() : this(statut: StatutKyc.nonSoumis);

  final StatutKyc statut;

  /// Format de la pièce envoyée, tel que le serveur l'a reconnu ; absent si rien n'a été envoyé.
  final FormatPieceIdentite? formatPiece;

  final DateTime? soumisLe;

  /// Instant de la validation ou du refus.
  final DateTime? decideLe;

  /// Explication d'un refus, rédigée par l'administrateur pour le prestataire.
  final String? motifRefus;

  bool get permetSoumission => statut.permetSoumission;

  @override
  List<Object?> get props => [statut, formatPiece, soumisLe, decideLe, motifRefus];
}
