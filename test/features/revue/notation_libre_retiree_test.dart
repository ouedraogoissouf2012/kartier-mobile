import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// #34 : `POST /users/evaluations` répond 410 depuis la revue en double aveugle (backend #59). Il
// permettait de noter n'importe qui, sans demande. Aucune ligne de l'application ne doit plus
// l'appeler, ni désigner elle-même l'évalué (`evalueId`) : la notation passe par la demande
// terminée, et le serveur déduit l'autre participant.

void main() {
  final sources = {
    for (final fichier in Directory('lib').listSync(recursive: true).whereType<File>())
      if (fichier.path.endsWith('.dart')) fichier.path.replaceAll(r'\', '/'): fichier.readAsStringSync(),
  };

  test('les sources sont lues (le garde-fou ne tourne pas à vide)', () {
    expect(sources.length, greaterThan(50));
    expect(sources.keys, contains('lib/features/revue/data/datasources/revue_remote_datasource.dart'));
  });

  test('aucun appel à /users/evaluations (chaîne de chemin dans le code)', () {
    final appel = RegExp(r'''['"]/users/evaluations''');
    expect([for (final MapEntry(:key, :value) in sources.entries) if (appel.hasMatch(value)) key], isEmpty);
  });

  test('aucun évalué choisi par l’application (champ evalueId)', () {
    expect([for (final MapEntry(:key, :value) in sources.entries) if (value.contains('evalueId')) key], isEmpty);
  });

  test('la notation passe par la revue d’une demande', () {
    expect(sources['lib/features/revue/data/datasources/revue_remote_datasource.dart'],
        contains("'/demandes/\${Uri.encodeComponent(demandeId)}/review'"));
  });
}
