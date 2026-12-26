import 'package:equatable/equatable.dart';

/// Pourquoi une photo de pièce d'identité n'a pas pu être obtenue ou préparée, sur l'appareil, avant
/// tout envoi. Chaque cas appelle une explication et une issue différentes à l'écran.
///
/// Objets simples, comparés par valeur : ils traversent l'isolat de préparation tels quels.
sealed class EchecPhoto extends Equatable implements Exception {
  const EchecPhoto();

  @override
  List<Object?> get props => [];

  @override
  String toString() => runtimeType.toString();
}

/// L'utilisateur a refusé l'accès à l'appareil photo : seuls les réglages du système le rendent.
final class AccesCameraRefuse extends EchecPhoto {
  const AccesCameraRefuse();
}

/// Aucune application d'appareil photo ne répond sur cet appareil.
final class AucuneCamera extends EchecPhoto {
  const AucuneCamera();
}

/// La photo choisie n'a pas pu être lue (fichier disparu, sélection invalide, préparation interrompue).
final class PhotoIntrouvable extends EchecPhoto {
  const PhotoIntrouvable();
}

/// Le contenu n'est pas une image que l'application sait lire (HEIC, fichier abîmé…).
final class PhotoIllisible extends EchecPhoto {
  const PhotoIllisible();
}

/// Photo en trop haute définition pour être préparée sans risque pour la mémoire de l'appareil.
final class PhotoTropGrande extends EchecPhoto {
  const PhotoTropGrande({required this.largeur, required this.hauteur});

  final int largeur;
  final int hauteur;

  @override
  List<Object?> get props => [largeur, hauteur];

  @override
  String toString() => 'PhotoTropGrande($largeur × $hauteur)';
}

/// Même réduite et compressée au plus fort, la pièce dépasse la taille que le serveur accepte.
final class PieceTropVolumineuse extends EchecPhoto {
  const PieceTropVolumineuse(this.octets);

  final int octets;

  @override
  List<Object?> get props => [octets];

  @override
  String toString() => 'PieceTropVolumineuse($octets octets)';
}
