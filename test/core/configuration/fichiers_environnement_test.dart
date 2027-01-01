import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/configuration/configuration_serveur.dart';
import 'package:kartier_mobile/core/configuration/configuration_serveur_invalide.dart';
import 'package:kartier_mobile/core/configuration/mode_compilation.dart';

// Fichiers d'exemple pour `flutter run --dart-define-from-file=config/environnements/<fichier>.json` (#22) : ils
// sont documentés dans le README, ils doivent donc rester exacts. Aucun n'est une configuration de production :
// l'adresse de production se passe à la construction de la version (README, « Version de production »).

final _dossier = Directory('config/environnements');

String _nom(File fichier) => fichier.uri.pathSegments.last;

void main() {
  final exemples = _dossier.listSync().whereType<File>().where((f) => _nom(f).endsWith('.exemple.json')).toList()
    ..sort((a, b) => _nom(a).compareTo(_nom(b)));

  test('les exemples cités par le README existent', () {
    expect(exemples.map(_nom), [
      'emulateur-android.exemple.json',
      'reseau-local.exemple.json',
      'simulateur-ios.exemple.json',
    ]);
  });

  for (final fichier in exemples) {
    group(_nom(fichier), () {
      late Map<String, dynamic> contenu;

      setUp(() => contenu = jsonDecode(fichier.readAsStringSync()) as Map<String, dynamic>);

      test('une seule clé, $cleUrlServeur, de type chaîne', () {
        expect(contenu.keys, [cleUrlServeur]);
        expect(contenu[cleUrlServeur], isA<String>());
      });

      test('adresse valide pour le développement (debug)', () {
        expect(() => ConfigurationServeur.depuis(contenu[cleUrlServeur] as String, mode: ModeCompilation.debug),
            returnsNormally);
      });

      test('refusée par une version de production : un exemple ne peut pas partir chez les utilisateurs', () {
        expect(
          () => ConfigurationServeur.depuis(contenu[cleUrlServeur] as String, mode: ModeCompilation.release),
          throwsA(isA<ConfigurationServeurInvalide>()),
        );
      });
    });
  }

  test('les fichiers locaux du dossier (adresse d’un poste) sont ignorés par git, les exemples versionnés', () {
    final regles = File('.gitignore').readAsLinesSync().map((l) => l.trim()).toList();

    expect(regles, contains('/config/environnements/*.json'));
    expect(regles, contains('!/config/environnements/*.exemple.json'));
    expect(regles.indexOf('!/config/environnements/*.exemple.json'),
        greaterThan(regles.indexOf('/config/environnements/*.json')),
        reason: 'l’exception doit suivre la règle qu’elle contredit');
  });
}
