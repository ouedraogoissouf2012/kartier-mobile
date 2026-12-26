import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/chat/domain/entities/identifiant_conversation.dart';

// Un identifiant de conversation est un UUID attribué par le serveur (`@PathVariable UUID` du
// backend) : seul un tel identifiant ouvre la page d'une conversation (#21).

void main() {
  group('identifiant de conversation', () {
    test('UUID canonique du serveur : accepté, en minuscules comme en majuscules', () {
      expect(estIdentifiantConversation('3f0c2a1e-5b7d-4c8e-9a6f-1d2e3c4b5a69'), isTrue);
      expect(estIdentifiantConversation('3F0C2A1E-5B7D-4C8E-9A6F-1D2E3C4B5A69'), isTrue);
      expect(estIdentifiantConversation('00000000-0000-0000-0000-000000000000'), isTrue);
    });

    test('segments littéraux d’une adresse : refusés (ancienne route « /chat/new »)', () {
      for (final litteral in ['new', 'nouvelle', 'ouvrir', 'conv-1', 'p-1', '']) {
        expect(estIdentifiantConversation(litteral), isFalse, reason: litteral);
      }
    });

    test('forme presque juste : refusée (tirets, longueur, caractères)', () {
      for (final presque in [
        '3f0c2a1e5b7d4c8e9a6f1d2e3c4b5a69', // sans tirets
        '3f0c2a1e-5b7d-4c8e-9a6f-1d2e3c4b5a6', // un chiffre en moins
        '3f0c2a1e-5b7d-4c8e-9a6f-1d2e3c4b5a690', // un chiffre en plus
        '3f0c2a1e-5b7d-4c8e-9a6f1-d2e3c4b5a69', // tiret déplacé
        '3f0c2a1g-5b7d-4c8e-9a6f-1d2e3c4b5a69', // « g » n'est pas hexadécimal
        ' 3f0c2a1e-5b7d-4c8e-9a6f-1d2e3c4b5a69', // espace en tête
        '3f0c2a1e-5b7d-4c8e-9a6f-1d2e3c4b5a69\n', // fin de ligne
        'x3f0c2a1e-5b7d-4c8e-9a6f-1d2e3c4b5a69', // préfixe
        '{3f0c2a1e-5b7d-4c8e-9a6f-1d2e3c4b5a69}', // accolades
      ]) {
        expect(estIdentifiantConversation(presque), isFalse, reason: presque);
      }
    });
  });
}
