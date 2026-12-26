import 'package:flutter/services.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

/// Substitut de la plateforme d'image_picker : le vrai `ImagePicker` tourne, seul le dialogue avec
/// Android est remplacé. Chaque appel est enregistré avec ses options.
class FakeImagePickerPlatform extends ImagePickerPlatform {
  /// Fichier rendu par le prochain appel (photo prise ou choisie) ; `null` : l'utilisateur renonce.
  XFile? fichierRendu;

  /// Erreur levée par le prochain appel, comme le greffon Android la lève.
  PlatformException? erreur;

  /// Réponse de `getLostData` (photo d'une activité détruite pendant la prise de vue).
  LostDataResponse donneesPerdues = LostDataResponse.empty();

  /// `getLostData` non implémenté (plateforme autre qu'Android).
  bool sansDonneesPerdues = false;

  final List<({ImageSource source, ImagePickerOptions options})> appels = [];
  int lecturesDonneesPerdues = 0;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    appels.add((source: source, options: options));
    final erreur = this.erreur;
    if (erreur != null) throw erreur;
    return fichierRendu;
  }

  @override
  Future<LostDataResponse> getLostData() async {
    lecturesDonneesPerdues++;
    if (sansDonneesPerdues) throw UnimplementedError('getLostData() has not been implemented.');
    return donneesPerdues;
  }
}
