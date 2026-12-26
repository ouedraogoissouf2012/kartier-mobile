import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Garde-fou du design system pour la page profil prestataire et le Trust Score (#7) :
// couleurs et typographie viennent du thème (`Theme.of(context)`), jamais de valeurs codées
// en dur ni d'API dépréciées. Les dossiers sont parcourus : un nouveau widget y est couvert
// sans modifier ce test.
//
// `edit_profile_page.dart` n'en fait pas partie : il n'est pas touché par cette refonte et
// contient encore `Colors.red` (même famille de dette que #27).

const _dossiers = [
  'lib/features/profile/presentation/widgets',
  'lib/features/trust_score/presentation',
];

const _fichiers = [
  'lib/features/profile/presentation/views/prestataire_profile_page.dart',
  'lib/features/profile/presentation/formatage_profil.dart',
];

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
};

void main() {
  final chemins = {
    ..._fichiers,
    for (final dossier in _dossiers)
      ...Directory(dossier)
          .listSync(recursive: true)
          .whereType<File>()
          .where((fichier) => fichier.path.endsWith('.dart'))
          .map((fichier) => fichier.path.replaceAll(r'\', '/')),
  }.toList()
    ..sort();

  test('les fichiers surveillés existent (le garde-fou ne tourne pas à vide)', () {
    expect(chemins.length, greaterThanOrEqualTo(10));
    for (final chemin in chemins) {
      expect(File(chemin).existsSync(), isTrue, reason: chemin);
    }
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
