import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/configuration/configuration_serveur.dart';
import 'package:kartier_mobile/core/configuration/configuration_serveur_invalide.dart';
import 'package:kartier_mobile/core/configuration/mode_compilation.dart';

ConfigurationServeur _lire(String? valeur, [ModeCompilation mode = ModeCompilation.debug]) =>
    ConfigurationServeur.depuis(valeur, mode: mode);

/// Le refus de [valeur] en [mode], qui DOIT être refusée.
ConfigurationServeurInvalide _refus(String? valeur, [ModeCompilation mode = ModeCompilation.debug]) {
  try {
    final acceptee = ConfigurationServeur.depuis(valeur, mode: mode);
    fail('« $valeur » acceptée en ${mode.name} : $acceptee');
  } on ConfigurationServeurInvalide catch (erreur) {
    return erreur;
  }
}

void main() {
  group('valeurs acceptées : l’API et le temps réel dérivent de la seule adresse du serveur', () {
    for (final mode in ModeCompilation.values) {
      test('https://api.example.org en ${mode.name}', () {
        final configuration = _lire('https://api.example.org', mode);

        expect(configuration.urlServeur, Uri.parse('https://api.example.org'));
        expect(configuration.urlApi.toString(), 'https://api.example.org/api/v1');
        expect(configuration.urlTempsReel.toString(), 'https://api.example.org/ws');
      });
    }

    test('port explicite gardé, sur l’API comme sur le temps réel (même hôte)', () {
      final configuration = _lire('https://api.example.org:8443', ModeCompilation.release);

      expect(configuration.urlApi.toString(), 'https://api.example.org:8443/api/v1');
      expect(configuration.urlTempsReel.toString(), 'https://api.example.org:8443/ws');
    });

    test('port par défaut du schéma retiré (443 en https, 80 en http)', () {
      expect(_lire('https://api.example.org:443').urlApi.toString(), 'https://api.example.org/api/v1');
      expect(_lire('http://serveur:80').urlApi.toString(), 'http://serveur/api/v1');
    });

    test('barre finale unique retirée : jamais de « // » dans les adresses dérivées', () {
      final configuration = _lire('https://api.example.org/');

      expect(configuration.urlServeur.toString(), 'https://api.example.org');
      expect(configuration.urlApi.toString(), 'https://api.example.org/api/v1');
      expect(configuration.urlTempsReel.toString(), 'https://api.example.org/ws');
    });

    for (final valeur in ['https://example.org/kartier', 'https://example.org/kartier/']) {
      test('préfixe de chemin d’un mandataire inverse ($valeur)', () {
        final configuration = _lire(valeur, ModeCompilation.release);

        expect(configuration.urlServeur.toString(), 'https://example.org/kartier');
        expect(configuration.urlApi.toString(), 'https://example.org/kartier/api/v1');
        expect(configuration.urlTempsReel.toString(), 'https://example.org/kartier/ws');
      });
    }

    test('préfixe à plusieurs segments', () {
      expect(_lire('https://example.org/services/kartier').urlApi.toString(),
          'https://example.org/services/kartier/api/v1');
    });

    test('schéma et hôte ramenés en minuscules', () {
      expect(_lire('HTTPS://API.Example.ORG').urlApi.toString(), 'https://api.example.org/api/v1');
    });

    group('HTTP en clair : développement local seulement', () {
      for (final mode in [ModeCompilation.debug, ModeCompilation.profile]) {
        test('émulateur Android (10.0.2.2) en ${mode.name}', () {
          final configuration = _lire('http://10.0.2.2:8080', mode);

          expect(configuration.urlApi.toString(), 'http://10.0.2.2:8080/api/v1');
          expect(configuration.urlTempsReel.toString(), 'http://10.0.2.2:8080/ws');
        });
      }

      test('poste sur le réseau local', () {
        expect(_lire('http://192.0.2.10:8080').urlApi.toString(), 'http://192.0.2.10:8080/api/v1');
      });

      test('simulateur iOS (localhost)', () {
        expect(_lire('http://localhost:8080').urlTempsReel.toString(), 'http://localhost:8080/ws');
      });

      test('IPv6 entre crochets', () {
        expect(_lire('http://[::1]:8080').urlApi.toString(), 'http://[::1]:8080/api/v1');
      });
    });

    test('deux écritures de la même adresse donnent la même configuration', () {
      final a = _lire('https://api.example.org');
      final b = _lire('HTTPS://api.example.org/');

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(_lire('https://api.example.org/kartier')));
      expect(a.toString(), contains('https://api.example.org'));
    });
  });

  group('valeurs refusées, avec un message qui dit quoi corriger', () {
    void refusee(String? valeur, MotifConfigurationInvalide motif, {Iterable<String> message = const []}) {
      test('${valeur == null ? 'null' : '« ${valeur.replaceAll('\n', r'\n')} »'} : ${motif.name}', () {
        final erreur = _refus(valeur);

        expect(erreur.motif, motif);
        expect(erreur.message, contains(cleUrlServeur));
        expect(erreur.message, contains('README'));
        for (final extrait in message) {
          expect(erreur.message, contains(extrait));
        }
      });
    }

    refusee(null, MotifConfigurationInvalide.absente, message: ['--dart-define']);
    refusee('', MotifConfigurationInvalide.absente, message: ['--dart-define']);
    refusee('   ', MotifConfigurationInvalide.absente, message: ['--dart-define']);

    refusee('https://api.example.org ', MotifConfigurationInvalide.malformee, message: ['espace']);
    refusee(' https://api.example.org', MotifConfigurationInvalide.malformee, message: ['espace']);
    refusee('http://serveur :8080', MotifConfigurationInvalide.malformee, message: ['espace']);
    refusee('https://api.example.org\n', MotifConfigurationInvalide.malformee, message: ['espace']);
    refusee('http://serveur:abc', MotifConfigurationInvalide.malformee, message: ['http://serveur:abc']);

    refusee('api.example.org', MotifConfigurationInvalide.schemaNonAutorise, message: ['https://']);
    refusee('localhost:8080', MotifConfigurationInvalide.schemaNonAutorise, message: ['https://']);
    refusee('/api/v1', MotifConfigurationInvalide.schemaNonAutorise);
    refusee('ws://api.example.org', MotifConfigurationInvalide.schemaNonAutorise, message: ['ws://']);
    refusee('wss://api.example.org', MotifConfigurationInvalide.schemaNonAutorise);
    refusee('ftp://api.example.org', MotifConfigurationInvalide.schemaNonAutorise);

    refusee('https:///kartier', MotifConfigurationInvalide.hoteManquant);
    refusee('http:8080', MotifConfigurationInvalide.hoteManquant);

    refusee('https://api.example.org?cle=1', MotifConfigurationInvalide.requeteOuFragment);
    refusee('https://api.example.org?', MotifConfigurationInvalide.requeteOuFragment);
    refusee('https://api.example.org#ancre', MotifConfigurationInvalide.requeteOuFragment);

    refusee('http://serveur:0', MotifConfigurationInvalide.portInvalide);
    refusee('http://serveur:65536', MotifConfigurationInvalide.portInvalide);

    refusee('https://api.example.org//', MotifConfigurationInvalide.cheminInvalide);
    refusee('https://example.org//kartier', MotifConfigurationInvalide.cheminInvalide);
    refusee('https://example.org/kartier//', MotifConfigurationInvalide.cheminInvalide);
    refusee('https://example.org/a/../kartier', MotifConfigurationInvalide.cheminInvalide);
    refusee('https://example.org/./kartier', MotifConfigurationInvalide.cheminInvalide);
    refusee('https://example.org/kartier/..', MotifConfigurationInvalide.cheminInvalide);

    // L'ancienne constante contenait « /api/v1 » : la recopier doublerait le chemin (/api/v1/api/v1).
    refusee('https://api.example.org/api/v1', MotifConfigurationInvalide.cheminDeLApi, message: ['/api/v1']);
    refusee('https://api.example.org/api/v1/', MotifConfigurationInvalide.cheminDeLApi);
    refusee('https://example.org/kartier/api/v1', MotifConfigurationInvalide.cheminDeLApi);
    refusee('https://api.example.org/ws', MotifConfigurationInvalide.cheminDeLApi, message: ['/ws']);

    test('port 65535 accepté (borne haute), port 1 accepté (borne basse)', () {
      expect(_lire('http://serveur:65535').urlApi.toString(), 'http://serveur:65535/api/v1');
      expect(_lire('http://serveur:1').urlApi.toString(), 'http://serveur:1/api/v1');
    });

    test('un préfixe « api » seul n’est pas le chemin de l’API : accepté', () {
      expect(_lire('https://example.org/api').urlApi.toString(), 'https://example.org/api/api/v1');
    });

    test('identifiants dans l’adresse : refusés, et jamais recopiés dans le message (journal)', () {
      final erreur = _refus('https://moi:motdepasse@api.example.org');

      expect(erreur.motif, MotifConfigurationInvalide.identifiantsDansUrl);
      expect(erreur.message, isNot(contains('motdepasse')));
      expect(erreur.message, contains('api.example.org'));
      expect(erreur.valeur, isNot(contains('motdepasse')));
      expect(erreur.toString(), isNot(contains('motdepasse')));
    });

    test('le message recopie la valeur fautive', () {
      expect(_refus('ftp://api.example.org').message, contains('ftp://api.example.org'));
      expect(_refus('ftp://api.example.org').valeur, 'ftp://api.example.org');
    });

    test('toString (journal de l’appareil, même en production) : le motif et le message', () {
      final erreur = _refus('ftp://api.example.org');

      expect(erreur.toString(), contains('schemaNonAutorise'));
      expect(erreur.toString(), contains(erreur.message));
    });
  });

  group('version de production (release)', () {
    test('HTTP en clair refusé : le jeton et les messages ne circulent jamais en clair', () {
      final erreur = _refus('http://api.example.org', ModeCompilation.release);

      expect(erreur.motif, MotifConfigurationInvalide.httpEnClairEnProduction);
      expect(erreur.message, contains('https://'));
      expect(erreur.message, contains('http://api.example.org'));
    });

    test('la même adresse HTTP est acceptée en debug et en profile : seul le mode change', () {
      expect(_lire('http://api.example.org', ModeCompilation.debug).urlApi.toString(),
          'http://api.example.org/api/v1');
      expect(_lire('http://api.example.org', ModeCompilation.profile).urlApi.toString(),
          'http://api.example.org/api/v1');
    });

    for (final valeur in [
      'https://localhost',
      'https://localhost:8443',
      'https://serveur.local',
      'https://10.0.2.2:8443',
      'https://192.168.1.20',
      'https://127.0.0.1',
      'https://[::1]',
      'https://[fd12::1]:8443',
    ]) {
      test('$valeur : hôte de réseau local refusé (injoignable depuis le téléphone d’un utilisateur)', () {
        final erreur = _refus(valeur, ModeCompilation.release);

        expect(erreur.motif, MotifConfigurationInvalide.hoteDeReseauLocalEnProduction);
        expect(erreur.message, contains(valeur));
      });

      test('$valeur : accepté en debug (développement local)', () {
        expect(() => _lire(valeur), returnsNormally);
      });
    }

    test('HTTP vers un hôte local en release : refus pour le HTTP d’abord', () {
      expect(_refus('http://10.0.2.2:8080', ModeCompilation.release).motif,
          MotifConfigurationInvalide.httpEnClairEnProduction);
    });

    test('les refus de forme valent aussi en release', () {
      expect(_refus(null, ModeCompilation.release).motif, MotifConfigurationInvalide.absente);
      expect(_refus('https://api.example.org/api/v1', ModeCompilation.release).motif,
          MotifConfigurationInvalide.cheminDeLApi);
    });
  });

  // Avec la constante fournie, la lecture est éprouvée par test_release/ (étape « release simulée » de la CI).
  test('lecture de CETTE compilation sans --dart-define : refus « absente », aucune adresse par défaut', () {
    expect(
      ConfigurationServeur.deCetteCompilation,
      throwsA(isA<ConfigurationServeurInvalide>()
          .having((e) => e.motif, 'motif', MotifConfigurationInvalide.absente)),
    );
  }, skip: const bool.hasEnvironment(cleUrlServeur) ? '$cleUrlServeur fournie à cette passe de tests' : false);
}
