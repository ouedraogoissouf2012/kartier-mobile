import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Configuration Android de la prise de vue (#12), vérifiée sur le manifeste de l'application. Les
// manifestes des greffons s'y ajoutent à la compilation : leur contenu (versions de pubspec.lock) est
// analysé dans la PR, ce test ne voit que celui de l'application.

final _manifeste = File('android/app/src/main/AndroidManifest.xml');

Set<String> _permissions(String manifeste) => {
      for (final m in RegExp(r'<uses-permission\s+android:name="([^"]+)"').allMatches(manifeste)) m.group(1)!,
    };

/// Le manifeste sans ses commentaires, qui citent les permissions écartées.
String _sansCommentaires(String manifeste) => manifeste.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');

void main() {
  late String manifeste;

  setUpAll(() => manifeste = _sansCommentaires(_manifeste.readAsStringSync()));

  test('permissions déclarées : réseau et position seulement', () {
    expect(_permissions(manifeste), {
      'android.permission.INTERNET',
      'android.permission.ACCESS_FINE_LOCATION',
      'android.permission.ACCESS_COARSE_LOCATION',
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
}
