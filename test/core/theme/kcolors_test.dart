import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/main.dart';

void main() {
  group('KColors — Warm Community (light)', () {
    test('primary est la couleur terracotta', () {
      expect(KColors.primary, const Color(0xFFE07B39));
    });

    test('background est la couleur crème', () {
      expect(KColors.background, const Color(0xFFFDF6EC));
    });

    test('accent est le vert sauge', () {
      expect(KColors.accent, const Color(0xFF7DA87B));
    });
  });

  group('KColorsDark — Glassmorphism Dark', () {
    test('primary est le cyan électrique', () {
      expect(KColorsDark.primary, const Color(0xFF00D4FF));
    });

    test('background est le fond sombre', () {
      expect(KColorsDark.background, const Color(0xFF0A0A0F));
    });

    test('secondary est le violet', () {
      expect(KColorsDark.secondary, const Color(0xFF9B5CF6));
    });
  });
}
