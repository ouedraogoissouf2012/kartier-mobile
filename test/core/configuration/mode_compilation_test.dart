import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/configuration/mode_compilation.dart';

void main() {
  group('ModeCompilation.depuis (constantes du framework)', () {
    test('ni release ni profile : debug', () {
      expect(ModeCompilation.depuis(release: false, profile: false), ModeCompilation.debug);
    });

    test('profile seul : profile', () {
      expect(ModeCompilation.depuis(release: false, profile: true), ModeCompilation.profile);
    });

    test('release seul : release', () {
      expect(ModeCompilation.depuis(release: true, profile: false), ModeCompilation.release);
    });

    test('release et profile à la fois (jamais vu) : la règle la plus stricte, release', () {
      expect(ModeCompilation.depuis(release: true, profile: true), ModeCompilation.release);
    });
  });

  test('la passe des tests unitaires est compilée en debug (kReleaseMode et kProfileMode faux)', () {
    expect(ModeCompilation.courant, ModeCompilation.debug);
  });

  group('HTTP en clair', () {
    test('accepté en debug (serveur de développement local)', () {
      expect(ModeCompilation.debug.accepteHttpEnClair, isTrue);
    });

    test('accepté en profile (mesures sur un appareil, serveur de développement)', () {
      expect(ModeCompilation.profile.accepteHttpEnClair, isTrue);
    });

    test('refusé en release : la version distribuée ne parle qu’en HTTPS', () {
      expect(ModeCompilation.release.accepteHttpEnClair, isFalse);
    });
  });

  group('serveur du poste de développement ou du réseau local', () {
    test('accepté en debug et en profile', () {
      expect(ModeCompilation.debug.accepteHoteDeReseauLocal, isTrue);
      expect(ModeCompilation.profile.accepteHoteDeReseauLocal, isTrue);
    });

    test('refusé en release : injoignable depuis le téléphone d’un utilisateur', () {
      expect(ModeCompilation.release.accepteHoteDeReseauLocal, isFalse);
    });
  });
}
