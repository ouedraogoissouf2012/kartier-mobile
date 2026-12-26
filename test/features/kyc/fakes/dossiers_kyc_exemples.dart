import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:kartier_mobile/features/kyc/domain/entities/dossier_kyc.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/format_piece_identite.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/piece_identite.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/statut_kyc.dart';

// Dossiers et pièces d'exemple pour les tests de présentation (le décodage est testé à part).

final soumisLeExemple = DateTime.utc(2026, 12, 24, 10, 15, 30);
final decideLeExemple = DateTime.utc(2026, 12, 24, 13, 15, 30);

const dossierNonSoumis = DossierKyc.nonSoumis();

DossierKyc dossierEnAttente({DateTime? soumisLe}) => DossierKyc(
      statut: StatutKyc.enAttente,
      formatPiece: FormatPieceIdentite.jpeg,
      soumisLe: soumisLe ?? soumisLeExemple,
    );

DossierKyc dossierValide() => DossierKyc(
      statut: StatutKyc.validee,
      formatPiece: FormatPieceIdentite.jpeg,
      soumisLe: soumisLeExemple,
      decideLe: decideLeExemple,
    );

DossierKyc dossierRefuse({String motif = 'Photo floue : nom et date de naissance illisibles'}) => DossierKyc(
      statut: StatutKyc.refusee,
      formatPiece: FormatPieceIdentite.jpeg,
      soumisLe: soumisLeExemple,
      decideLe: decideLeExemple,
      motifRefus: motif,
    );

/// Photo brute telle que l'acquisition la rend (le contenu n'est pas décodé par les substituts).
Uint8List photoBrute([int graine = 1]) => Uint8List.fromList([0xFF, 0xD8, 0xFF, graine, graine, graine]);

/// Pièce préparée : un vrai PNG de [largeur] × [hauteur] (l'aperçu de la page doit pouvoir le
/// décoder), annoncé JPEG comme ceux du préparateur.
PieceIdentite pieceExemple({int largeur = 4, int hauteur = 3}) => PieceIdentite(
      octets: img.encodePng(img.Image(width: largeur, height: hauteur)),
      format: FormatPieceIdentite.jpeg,
      largeur: largeur,
      hauteur: hauteur,
    );
