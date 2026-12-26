import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Garde-fou du design system pour l'affichage hors ligne (#15) : couleurs et typographie viennent du
// thème (`Theme.of(context)`, `CouleursStatut`), jamais de valeurs codées en dur ni d'API dépréciées.
// Fichiers nommés un à un : les dossiers du chat contiennent encore des couleurs en dur antérieures.

const _fichiers = [
  'lib/core/hors_ligne/bandeau_hors_ligne.dart',
  'lib/features/chat/presentation/libelles_envoi.dart',
  'lib/features/chat/presentation/widgets/statut_envoi.dart',
  'lib/features/chat/presentation/widgets/indicateur_connexion_chat.dart',
  'lib/features/demandes/presentation/echec_lecture_demandes.dart',
];

const _interdits = {
  'Color(0x': 'couleur codée en dur : utiliser Theme.of(context).colorScheme ou CouleursStatut',
  'Color.fromARGB': 'couleur codée en dur : utiliser Theme.of(context).colorScheme ou CouleursStatut',
  'Color.fromRGBO': 'couleur codée en dur : utiliser Theme.of(context).colorScheme ou CouleursStatut',
  'Colors.': 'palette Material brute : utiliser Theme.of(context).colorScheme ou CouleursStatut',
  'KColors': 'constante de palette : passer par le thème (clair et sombre)',
  'withOpacity': 'API dépréciée : withValues(alpha: …)',
  'GoogleFonts': 'police codée en dur : utiliser Theme.of(context).textTheme',
  'fontFamily': 'police codée en dur : utiliser Theme.of(context).textTheme',
  'fontSize': 'taille codée en dur : utiliser Theme.of(context).textTheme',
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
