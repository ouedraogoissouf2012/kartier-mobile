import 'dart:typed_data';

import '../entities/source_photo.dart';

/// Obtient la photo d'une pièce d'identité auprès du système (appareil photo, sélecteur de photos).
///
/// Vie privée : la photo est rendue en mémoire, et le fichier temporaire que le système a pu écrire
/// est effacé avant que la méthode ne rende la main, qu'elle réussisse ou non. Rien n'est jamais
/// enregistré dans la galerie de l'appareil.
abstract class AcquisitionPhoto {
  /// Le contenu brut de la photo, ou `null` si l'utilisateur a renoncé (ou si un sélecteur est déjà
  /// ouvert). Lève un `EchecPhoto` : `AccesCameraRefuse`, `AucuneCamera` ou `PhotoIntrouvable`.
  Future<Uint8List?> prendre(SourcePhoto source);

  /// Photo prise juste avant que le système n'arrête l'application faute de mémoire (l'appareil photo
  /// était au premier plan), ou `null`. Une fois rendue, elle n'est plus récupérable : son fichier
  /// temporaire est effacé. Mêmes échecs que [prendre].
  Future<Uint8List?> recupererPhotoPerdue();
}
