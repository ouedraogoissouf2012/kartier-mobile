import 'dart:typed_data';

import '../entities/piece_identite.dart';

/// Transforme une photo brute en pièce prête à l'envoi (`ReglesPieceIdentite`) : redressée selon son
/// orientation, réduite, réencodée en JPEG, sans aucune métadonnée (position GPS, modèle d'appareil,
/// date de prise de vue…), et assez légère pour être acceptée par le serveur.
abstract class PreparateurPiece {
  /// Lève un `EchecPhoto` : `PhotoIllisible`, `PhotoTropGrande` ou `PieceTropVolumineuse`.
  Future<PieceIdentite> preparer(Uint8List photoBrute);
}
