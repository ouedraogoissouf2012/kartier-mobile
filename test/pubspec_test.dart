import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pubspec.yaml déclare google_fonts', () {
    final content = File('pubspec.yaml').readAsStringSync();
    expect(content, contains('google_fonts'));
  });
}
