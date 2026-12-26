import 'dart:typed_data';

import 'format_piece_identite.dart';

/// Pièce d'identité prête à l'envoi : le contenu exact qui partira, déjà préparé (redressé, réduit,
/// réencodé, sans métadonnées). Elle ne vit qu'en mémoire, jamais dans un fichier.
///
/// Égalité par identité : deux pièces ne sont « la même » que si c'est le même objet, ce qui évite
/// de comparer des mégaoctets à chaque émission d'état.
class PieceIdentite {
  const PieceIdentite({
    required this.octets,
    required this.format,
    required this.largeur,
    required this.hauteur,
  });

  final Uint8List octets;
  final FormatPieceIdentite format;
  final int largeur;
  final int hauteur;

  int get taille => octets.length;

  /// Jamais le contenu : une pièce d'identité ne doit pas finir dans un journal.
  @override
  String toString() => 'PieceIdentite(${format.name}, $largeur × $hauteur, $taille octets)';
}
