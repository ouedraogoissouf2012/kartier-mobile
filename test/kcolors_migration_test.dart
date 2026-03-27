import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

const _filesToCheck = [
  'lib/features/demandes/presentation/widgets/statut_chip.dart',
  'lib/features/demandes/presentation/views/mes_demandes_page.dart',
];

const _forbidden = [
  'Colors.blue',
  'Colors.orange',
  'Colors.green',
  'Colors.grey',
  'Colors.red',
];

void main() {
  for (final path in _filesToCheck) {
    final content = File(path).readAsStringSync();
    for (final pattern in _forbidden) {
      test('$path ne contient plus $pattern', () {
        expect(content, isNot(contains(pattern)),
            reason: 'Utiliser KColors à la place de $pattern dans $path');
      });
    }
  }
}
