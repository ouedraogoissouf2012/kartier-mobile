import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Garde-fou du design system pour la page d'inscription et ses widgets (#6, voir #27) :
// couleurs et typographie viennent du thème (`Theme.of(context)`), jamais de valeurs
// codées en dur ni d'API dépréciées.

const _fichiers = [
  'lib/features/auth/presentation/views/register_page.dart',
  'lib/features/auth/presentation/widgets/hero_auth.dart',
  'lib/features/auth/presentation/widgets/champ_role_inscription.dart',
  'lib/features/auth/presentation/widgets/bandeau_erreur_auth.dart',
];

const _interdits = {
  'Color(0x': 'couleur codée en dur : utiliser Theme.of(context).colorScheme',
  'Color.fromARGB': 'couleur codée en dur : utiliser Theme.of(context).colorScheme',
  'Color.fromRGBO': 'couleur codée en dur : utiliser Theme.of(context).colorScheme',
  'Colors.': 'palette Material brute : utiliser Theme.of(context).colorScheme',
  'withOpacity': 'API dépréciée : withValues(alpha: …)',
  'GoogleFonts': 'police codée en dur : utiliser Theme.of(context).textTheme',
  'fontFamily': 'police codée en dur : utiliser Theme.of(context).textTheme',
};

void main() {
  for (final chemin in _fichiers) {
    final source = File(chemin).readAsStringSync();
    for (final MapEntry(key: motif, value: raison) in _interdits.entries) {
      test('$chemin ne contient pas « $motif »', () {
        expect(source, isNot(contains(motif)), reason: raison);
      });
    }
  }
}
