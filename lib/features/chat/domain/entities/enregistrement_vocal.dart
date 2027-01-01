import 'package:equatable/equatable.dart';

/// Un message vocal enregistré sur l'appareil, prêt à être écouté puis envoyé. Son fichier vit dans le
/// cache privé de l'application et disparaît après l'envoi ou l'abandon.
final class EnregistrementVocal extends Equatable {
  const EnregistrementVocal({required this.chemin, required this.duree, required this.taille});

  /// Fichier M4A (AAC) écrit par l'enregistreur.
  final String chemin;

  /// Durée chronométrée pendant l'enregistrement, pour l'affichage : le serveur mesure la sienne dans
  /// le fichier et seule celle-ci fait foi.
  final Duration duree;

  /// Taille du fichier, en octets.
  final int taille;

  @override
  List<Object?> get props => [chemin, duree, taille];
}
