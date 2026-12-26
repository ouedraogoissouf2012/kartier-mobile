import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Garde-fou du design system pour la feuille d'évaluation (#11) : couleurs et typographie viennent
// du thème (`Theme.of(context)`, `CouleursStatut`), jamais de valeurs codées en dur ni d'API
// dépréciées. Le dossier est parcouru : un nouveau widget y est couvert sans modifier ce test.

const _dossiers = ['lib/features/revue/presentation'];

const _interdits = {
  'Color(0x': 'couleur codée en dur : utiliser Theme.of(context).colorScheme',
  'Color.fromARGB': 'couleur codée en dur : utiliser Theme.of(context).colorScheme',
  'Color.fromRGBO': 'couleur codée en dur : utiliser Theme.of(context).colorScheme',
  'Colors.': 'palette Material brute : utiliser Theme.of(context).colorScheme',
  'KColors': 'constante de palette : passer par le thème (clair et sombre)',
  'withOpacity': 'API dépréciée : withValues(alpha: …)',
  'GoogleFonts': 'police codée en dur : utiliser Theme.of(context).textTheme',
  'fontFamily': 'police codée en dur : utiliser Theme.of(context).textTheme',
  'fontSize': 'taille codée en dur : utiliser Theme.of(context).textTheme',
  'DateTime.parse': 'date du serveur : passer par dateDuServeur (core/network/date_serveur.dart)',
};

void main() {
  final chemins = [
    for (final dossier in _dossiers)
      ...Directory(dossier)
          .listSync(recursive: true)
          .whereType<File>()
          .where((fichier) => fichier.path.endsWith('.dart'))
          .map((fichier) => fichier.path.replaceAll(r'\', '/')),
  ]..sort();

  test('les fichiers surveillés existent (le garde-fou ne tourne pas à vide)', () {
    expect(chemins.length, greaterThanOrEqualTo(10));
    expect(chemins, contains('lib/features/revue/presentation/views/feuille_revue.dart'));
    expect(chemins, contains('lib/features/revue/presentation/widgets/selecteur_note.dart'));
  });

  for (final chemin in chemins) {
    final source = File(chemin).readAsStringSync();
    for (final MapEntry(key: motif, value: raison) in _interdits.entries) {
      test('$chemin ne contient pas « $motif »', () {
        expect(source, isNot(contains(motif)), reason: raison);
      });
    }
  }
}
