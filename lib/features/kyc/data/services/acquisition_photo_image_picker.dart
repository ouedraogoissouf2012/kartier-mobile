import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart' show ImagePickerPlatform;

import '../../domain/entities/echec_photo.dart';
import '../../domain/entities/source_photo.dart';
import '../../domain/services/acquisition_photo.dart';

/// Photo de la pièce d'identité par `image_picker`, sans aucune permission Android :
/// - appareil photo : intention système `ACTION_IMAGE_CAPTURE`, la photo étant écrite par
///   l'application d'appareil photo dans le cache privé de Kartier (et non dans la galerie) ;
/// - galerie : sélecteur de photos du système (Android 13+, et Android 12 et moins par le module
///   Google Play), qui n'accorde l'accès qu'à la photo choisie.
///
/// Le greffon recopie la photo dans le cache privé de l'application : cette copie est lue puis
/// effacée aussitôt. La photo est demandée brute : la réduction native du greffon laisserait la
/// copie d'origine en clair dans le cache (galerie) et recopierait les métadonnées, position GPS
/// comprise ; la préparation se fait ensuite en mémoire (`PreparateurPiece`).
class AcquisitionPhotoImagePicker implements AcquisitionPhoto {
  /// Active, sur Android, le sélecteur de photos du système pour toutes les versions
  /// (`useAndroidPhotoPicker`, désactivé par défaut par le greffon pour Android 12 et moins).
  AcquisitionPhotoImagePicker({ImagePicker? selecteur}) : _selecteur = selecteur ?? ImagePicker() {
    final plateforme = ImagePickerPlatform.instance;
    if (plateforme is ImagePickerAndroid) plateforme.useAndroidPhotoPicker = true;
  }

  final ImagePicker _selecteur;

  @override
  Future<Uint8List?> prendre(SourcePhoto source) async {
    final XFile? fichier;
    try {
      fichier = await _selecteur.pickImage(
        source: switch (source) {
          SourcePhoto.camera => ImageSource.camera,
          SourcePhoto.galerie => ImageSource.gallery,
        },
        requestFullMetadata: false,
      );
    } on PlatformException catch (erreur) {
      // Second appui pendant qu'un sélecteur est ouvert : le premier suit son cours.
      if (erreur.code == 'already_active') return null;
      throw _echecDepuis(erreur);
    }
    if (fichier == null) return null; // l'utilisateur a renoncé
    return _lireEtEffacer([fichier]);
  }

  @override
  Future<Uint8List?> recupererPhotoPerdue() async {
    final LostDataResponse perdue;
    try {
      perdue = await _selecteur.retrieveLostData();
    } on UnimplementedError {
      return null; // seul Android arrête l'application pendant la prise de vue
    }
    if (perdue.isEmpty) return null;
    final erreur = perdue.exception;
    if (erreur != null) throw _echecDepuis(erreur);
    final fichiers = perdue.files ?? [if (perdue.file case final fichier?) fichier];
    return fichiers.isEmpty ? null : _lireEtEffacer(fichiers);
  }

  /// Contenu du premier fichier ; tous sont effacés, que la lecture réussisse ou non.
  static Future<Uint8List> _lireEtEffacer(List<XFile> fichiers) async {
    try {
      final octets = await fichiers.first.readAsBytes();
      if (octets.isEmpty) throw const PhotoIntrouvable();
      return octets;
    } on FileSystemException {
      throw const PhotoIntrouvable();
    } finally {
      for (final fichier in fichiers) {
        await _effacer(fichier.path);
      }
    }
  }

  static Future<void> _effacer(String chemin) async {
    try {
      await File(chemin).delete();
    } on FileSystemException {
      // Déjà absent (copie jamais écrite) : il n'y a rien d'autre à effacer.
    }
  }

  static EchecPhoto _echecDepuis(PlatformException erreur) => switch (erreur.code) {
        'camera_access_denied' => const AccesCameraRefuse(),
        'no_available_camera' => const AucuneCamera(),
        _ => const PhotoIntrouvable(),
      };
}
