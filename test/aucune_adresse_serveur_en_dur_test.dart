import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Garde-fou de #22 : l'adresse du serveur ne vient QUE de la configuration de compilation (KARTIER_URL_SERVEUR).
// L'application contenait `http://192.168.1.14:8080` (poste de développement, HTTP en clair) à deux endroits, et
// les variantes en commentaire. Ce test échoue si une adresse écrite en dur réapparaît dans lib/ :
//   - une URL en clair vers un hôte (http://…, ws://…), même en commentaire ;
//   - une adresse IPv4 ou « localhost », même en commentaire ;
//   - une URL chiffrée vers un hôte (https://…, wss://…) dans le code ; un lien de documentation dans une ligne de
//     commentaire reste permis.

final _urlEnClair = RegExp(r'\b(?:http|ws)://[A-Za-z0-9\[]', caseSensitive: false);
final _urlChiffree = RegExp(r'\b(?:https|wss)://[A-Za-z0-9\[]', caseSensitive: false);
final _ipv4 = RegExp(r'(?<![\d.])(?:\d{1,3}\.){3}\d{1,3}(?![\d.])');
final _localhost = RegExp(r'\blocalhost\b', caseSensitive: false);

/// Le seul fichier où adresses IPv4 et « localhost » sont des DONNÉES : les plages de réseau local que la version de
/// production refuse. Ce ne sont pas des adresses de serveur ; les URL y restent interdites comme partout.
const _classificationDesHotes = 'lib/core/configuration/hote_reseau_local.dart';

/// Lignes de [source] qui écrivent une adresse de serveur en dur, numérotées à partir de 1. Avec
/// [classificationDesHotes], les adresses IPv4 et « localhost » sont permises (voir [_classificationDesHotes]).
List<String> adressesEnDur(String source, {bool classificationDesHotes = false}) {
  final trouvees = <String>[];
  final lignes = source.split('\n');
  for (var i = 0; i < lignes.length; i++) {
    final ligne = lignes[i];
    final commentaire = ligne.trimLeft().startsWith('//');
    if (_urlEnClair.hasMatch(ligne) ||
        (!classificationDesHotes && (_ipv4.hasMatch(ligne) || _localhost.hasMatch(ligne))) ||
        (!commentaire && _urlChiffree.hasMatch(ligne))) {
      trouvees.add('${i + 1}: ${ligne.trim()}');
    }
  }
  return trouvees;
}

void main() {
  group('détecteur (auto-test : un contrôle qui ne détecte rien passerait en silence)', () {
    for (final ligne in [
      "const String _baseUrl = 'http://192.168.1.14:8080/api/v1'; // Téléphone physique (WiFi local)",
      "// const String _baseUrl = 'http://10.0.2.2:8080/api/v1';    // Émulateur Android",
      "// const String _baseUrl = 'http://localhost:8080/api/v1'; // Simulateur iOS",
      "        url: 'http://192.168.1.14:8080/ws',",
      "final url = 'ws://serveur:8080/ws';",
      "final url = 'HTTP://Serveur/api/v1';",
      "final api = 'https://api.example.org/api/v1';",
      "final temps = 'wss://api.example.org/ws';",
      "final hote = '10.0.2.2';",
      "final hote = 'localhost';",
      "/// Le serveur tourne sur 127.0.0.1 en développement.",
      "final ipv6 = 'http://[::1]:8080';",
    ]) {
      test('détecte : $ligne', () {
        expect(adressesEnDur(ligne), hasLength(1));
      });
    }

    for (final ligne in [
      "/// Échanges avec `KycController` (kartier-backend, `/api/v1/prestataires/kyc`). Les corps sont rendus",
      "  /// `baseUrl`). Refusé : ce qui ne commence pas par `/` (une URL `https://…`), une requête ou un",
      "  // Voir https://developer.android.com/training/articles/security-config",
      "/// Schémas acceptés : https, et http en développement.",
      "final segments = ['api', 'v1'];",
      "final version = '1.2.3';",
      "final chemin = '/ws';",
      "final heure = DateTime(2026, 12, 26, 10, 15);",
    ]) {
      test('ignore : $ligne', () {
        expect(adressesEnDur(ligne), isEmpty);
      });
    }

    test('numérote les lignes trouvées', () {
      expect(adressesEnDur("a\nb\nfinal u = 'http://192.168.1.14:8080';"), ["3: final u = 'http://192.168.1.14:8080';"]);
    });

    test('fichier de classification des hôtes : plages permises, URL toujours interdites', () {
      expect(adressesEnDur("o[0] == 10 || // privé 10.0.0.0/8", classificationDesHotes: true), isEmpty);
      expect(adressesEnDur("const domaines = ['localhost', 'local'];", classificationDesHotes: true), isEmpty);
      expect(adressesEnDur("final u = 'http://10.0.2.2:8080';", classificationDesHotes: true), hasLength(1));
      expect(adressesEnDur("final u = 'https://api.example.org';", classificationDesHotes: true), hasLength(1));
    });
  });

  test('aucune adresse de serveur en dur dans lib/', () {
    final fichiers = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    final chemins = fichiers.map((f) => f.path.replaceAll(r'\', '/')).toList();

    // Le contrôle porte bien sur tout le code, dont les deux fichiers fautifs d'origine ; l'exception désigne un
    // fichier qui existe (renommé, elle ne couvrirait plus rien et un autre fichier pourrait en hériter).
    expect(fichiers.length, greaterThan(50));
    expect(chemins, contains('lib/core/network/api_client.dart'));
    expect(chemins, contains('lib/features/chat/data/datasources/chat_remote_datasource.dart'));
    expect(chemins, contains(_classificationDesHotes));

    final fautes = [
      for (final (i, fichier) in fichiers.indexed)
        for (final ligne in adressesEnDur(fichier.readAsStringSync(),
            classificationDesHotes: chemins[i] == _classificationDesHotes))
          '${chemins[i]}:$ligne',
    ];
    expect(fautes, isEmpty,
        reason: 'adresse de serveur écrite en dur : la lire de ConfigurationServeur (--dart-define=KARTIER_URL_SERVEUR)');
  });
}
