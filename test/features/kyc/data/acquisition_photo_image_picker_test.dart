import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:kartier_mobile/features/kyc/data/services/acquisition_photo_image_picker.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/echec_photo.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/source_photo.dart';

import '../fakes/fake_image_picker_platform.dart';

void main() {
  late ImagePickerPlatform plateformeDOrigine;
  late FakeImagePickerPlatform plateforme;
  late Directory cache;

  setUp(() {
    plateformeDOrigine = ImagePickerPlatform.instance;
    plateforme = FakeImagePickerPlatform();
    ImagePickerPlatform.instance = plateforme;
    cache = Directory.systemTemp.createTempSync('kartier-kyc-');
  });

  tearDown(() {
    ImagePickerPlatform.instance = plateformeDOrigine;
    if (cache.existsSync()) cache.deleteSync(recursive: true);
  });

  final contenu = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]);

  /// Fichier temporaire tel que le greffon l'écrit dans le cache de l'application.
  File fichierDuGreffon(String nom, [Uint8List? octets]) =>
      File('${cache.path}${Platform.pathSeparator}$nom')..writeAsBytesSync(octets ?? contenu);

  group('prendre', () {
    for (final (source, attendue) in [
      (SourcePhoto.camera, ImageSource.camera),
      (SourcePhoto.galerie, ImageSource.gallery),
    ]) {
      test('$source : contenu rendu en mémoire, fichier temporaire effacé', () async {
        final fichier = fichierDuGreffon('${source.name}.jpg');
        plateforme.fichierRendu = XFile(fichier.path);

        final octets = await AcquisitionPhotoImagePicker().prendre(source);

        expect(octets, contenu);
        expect(fichier.existsSync(), isFalse, reason: 'la pièce d’identité ne reste pas dans le cache');
        expect(plateforme.appels.single.source, attendue);
      });
    }

    test('photo brute demandée au greffon : aucune réduction native (elle laisserait une copie en clair '
        'dans le cache et recopierait la position GPS), métadonnées complètes non demandées', () async {
      plateforme.fichierRendu = XFile(fichierDuGreffon('a.jpg').path);

      await AcquisitionPhotoImagePicker().prendre(SourcePhoto.galerie);

      final options = plateforme.appels.single.options;
      expect([options.maxWidth, options.maxHeight, options.imageQuality], everyElement(isNull));
      expect(options.requestFullMetadata, isFalse);
      expect(options.preferredCameraDevice, CameraDevice.rear);
    });

    test('l’utilisateur renonce : null, rien à effacer', () async {
      plateforme.fichierRendu = null;

      expect(await AcquisitionPhotoImagePicker().prendre(SourcePhoto.camera), isNull);
    });

    test('fichier disparu avant lecture : PhotoIntrouvable', () async {
      plateforme.fichierRendu = XFile('${cache.path}${Platform.pathSeparator}absent.jpg');

      await expectLater(AcquisitionPhotoImagePicker().prendre(SourcePhoto.galerie), throwsA(isA<PhotoIntrouvable>()));
    });

    test('fichier vide : PhotoIntrouvable, et effacé quand même', () async {
      final fichier = fichierDuGreffon('vide.jpg', Uint8List(0));
      plateforme.fichierRendu = XFile(fichier.path);

      await expectLater(AcquisitionPhotoImagePicker().prendre(SourcePhoto.galerie), throwsA(isA<PhotoIntrouvable>()));
      expect(fichier.existsSync(), isFalse);
    });

    group('erreurs du greffon Android : échec typé', () {
      for (final (code, attendu) in <(String, Matcher)>[
        ('camera_access_denied', isA<AccesCameraRefuse>()),
        ('no_available_camera', isA<AucuneCamera>()),
        ('no_valid_image_uri', isA<PhotoIntrouvable>()),
        ('code_inconnu', isA<PhotoIntrouvable>()),
      ]) {
        test(code, () async {
          plateforme.erreur = PlatformException(code: code, message: 'message du greffon');

          await expectLater(AcquisitionPhotoImagePicker().prendre(SourcePhoto.camera), throwsA(attendu));
        });
      }

      test('already_active (sélecteur déjà ouvert, double appui) : null, rien à signaler', () async {
        plateforme.erreur = PlatformException(code: 'already_active');

        expect(await AcquisitionPhotoImagePicker().prendre(SourcePhoto.galerie), isNull);
      });
    });
  });

  group('recupererPhotoPerdue (activité détruite pendant la prise de vue)', () {
    test('rien de perdu : null', () async {
      expect(await AcquisitionPhotoImagePicker().recupererPhotoPerdue(), isNull);
      expect(plateforme.lecturesDonneesPerdues, 1);
    });

    test('photo retrouvée : rendue en mémoire, fichier effacé', () async {
      final fichier = fichierDuGreffon('perdue.jpg');
      plateforme.donneesPerdues = LostDataResponse(file: XFile(fichier.path), type: RetrieveType.image);

      expect(await AcquisitionPhotoImagePicker().recupererPhotoPerdue(), contenu);
      expect(fichier.existsSync(), isFalse);
    });

    test('plusieurs fichiers retrouvés : le premier rendu, tous effacés', () async {
      final premier = fichierDuGreffon('1.jpg');
      final second = fichierDuGreffon('2.jpg', Uint8List.fromList([9, 9, 9]));
      plateforme.donneesPerdues = LostDataResponse(
        file: XFile(premier.path),
        files: [XFile(premier.path), XFile(second.path)],
        type: RetrieveType.image,
      );

      expect(await AcquisitionPhotoImagePicker().recupererPhotoPerdue(), contenu);
      expect([premier.existsSync(), second.existsSync()], [false, false]);
    });

    test('erreur retrouvée (accès à l’appareil photo refusé) : échec typé', () async {
      plateforme.donneesPerdues = LostDataResponse(
        exception: PlatformException(code: 'camera_access_denied'),
        type: RetrieveType.image,
      );

      await expectLater(AcquisitionPhotoImagePicker().recupererPhotoPerdue(), throwsA(isA<AccesCameraRefuse>()));
    });

    test('plateforme sans cette notion (autre qu’Android) : null', () async {
      plateforme.sansDonneesPerdues = true;

      expect(await AcquisitionPhotoImagePicker().recupererPhotoPerdue(), isNull);
    });
  });

  test('Android : le sélecteur de photos du système est activé (Android 12 et moins compris)', () {
    final android = ImagePickerAndroid();
    ImagePickerPlatform.instance = android;
    expect(android.useAndroidPhotoPicker, isFalse, reason: 'valeur par défaut du greffon');

    AcquisitionPhotoImagePicker();

    expect(android.useAndroidPhotoPicker, isTrue);
  });
}
