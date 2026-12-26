import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Permissions Android, vérifiées sur le manifeste de l'application (#12 : prise de vue ; #13 : micro)
// et, pour les greffons des messages vocaux, sur leur propre manifeste tel que pub l'a téléchargé
// (versions de pubspec.lock) : c'est lui que Gradle fusionne dans l'application.

final _manifeste = File('android/app/src/main/AndroidManifest.xml');

Set<String> _permissions(String manifeste) => {
      for (final m in RegExp(r'<uses-permission(?:-sdk-\d+)?\s+android:name="([^"]+)"').allMatches(manifeste))
        m.group(1)!,
    };

/// Le manifeste sans ses commentaires, qui citent les permissions écartées.
String _sansCommentaires(String manifeste) => manifeste.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');

/// Manifeste Android du greffon [paquet], d'après `.dart_tool/package_config.json`.
String _manifesteDuGreffon(String paquet) {
  final configuration = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map<String, dynamic>;
  final entree = (configuration['packages'] as List).cast<Map<String, dynamic>>().singleWhere((p) => p['name'] == paquet);
  // rootUri d'un paquet hébergé n'a pas de « / » final : sans lui, resolve() remplacerait son dernier segment.
  final brut = entree['rootUri'] as String;
  final racine = Uri.parse(brut.endsWith('/') ? brut : '$brut/');
  final dossier = racine.hasScheme ? racine : Uri.file('${Directory.current.path}/.dart_tool/').resolveUri(racine);
  return File.fromUri(dossier.resolve('android/src/main/AndroidManifest.xml')).readAsStringSync();
}

void main() {
  late String manifeste;

  setUpAll(() => manifeste = _sansCommentaires(_manifeste.readAsStringSync()));

  test('permissions déclarées : réseau, position et micro seulement', () {
    expect(_permissions(manifeste), {
      'android.permission.INTERNET',
      'android.permission.ACCESS_FINE_LOCATION',
      'android.permission.ACCESS_COARSE_LOCATION',
      'android.permission.RECORD_AUDIO',
    });
  });

  for (final permission in [
    'READ_MEDIA_IMAGES',
    'READ_MEDIA_VISUAL_USER_SELECTED',
    'READ_EXTERNAL_STORAGE',
    'WRITE_EXTERNAL_STORAGE',
    'MANAGE_EXTERNAL_STORAGE',
  ]) {
    test('$permission absente : la galerie passe par le sélecteur de photos du système', () {
      expect(manifeste, isNot(contains('android.permission.$permission')));
    });
  }

  test('CAMERA absente : déclarée, image_picker devrait la demander et un refus bloquerait la prise de vue', () {
    expect(manifeste, isNot(contains('android.permission.CAMERA')));
  });

  test('activité principale sans launchMode singleInstance (image_picker y rendrait toujours « annulé »)', () {
    expect(manifeste, contains('android:launchMode="singleTop"'));
    expect(manifeste, isNot(contains('singleInstance')));
  });

  group('messages vocaux (#13)', () {
    for (final permission in [
      'MODIFY_AUDIO_SETTINGS',
      'BLUETOOTH',
      'BLUETOOTH_CONNECT',
      'FOREGROUND_SERVICE',
      'FOREGROUND_SERVICE_MICROPHONE',
      'WAKE_LOCK',
      'READ_MEDIA_AUDIO',
    ]) {
      test('$permission absente du manifeste de l’application', () {
        expect(_permissions(manifeste), isNot(contains('android.permission.$permission')));
      });
    }

    test('greffon record_android : le micro seulement, aucun service déclaré', () {
      final greffon = _sansCommentaires(_manifesteDuGreffon('record_android'));

      expect(_permissions(greffon), {'android.permission.RECORD_AUDIO'});
      expect(greffon, isNot(contains('<service')));
    });

    test('greffon audioplayers_android : aucune permission', () {
      expect(_permissions(_sansCommentaires(_manifesteDuGreffon('audioplayers_android'))), isEmpty);
    });
  });
}
