import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Trafic HTTP en clair côté Android (#22).
//
// Ce que la politique Android couvre, et ce qu'elle ne couvre pas (Flutter 3.38.5, lu dans les sources du moteur) :
// le client HTTP de Dart (Dio, WebSocket du chat) n'y est PAS soumis. L'embarqueur Android ne passe jamais
// `--disallow-insecure-connections` (FlutterLoader.java), donc `may_insecurely_connect_to_all_domains` reste vrai
// (shell/common/switches.cc) et le crochet de dart:io (lib/ui/hooks.dart, `_getHttpConnectionHookClosure`) laisse
// tout passer. La règle « HTTPS seulement en production » est donc tenue côté Dart, par ConfigurationServeur.
//
// La politique Android protège le reste (réseau natif : lecteurs multimédias, WebView…) : en dehors du debug,
// aucun manifeste ne doit rouvrir le clair, que l'API 28+ refuse par défaut.

final _sourceSets = Directory('android/app/src');

/// Le manifeste sans ses commentaires.
String _sansCommentaires(String manifeste) => manifeste.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');

final _clairAutorise = RegExp(r'android:usesCleartextTraffic\s*=\s*"true"');
final _configurationReseau = RegExp(r'android:networkSecurityConfig\s*=');
final _clairPermisDansConfiguration = RegExp(r'cleartextTrafficPermitted\s*=\s*"true"');

/// Manifestes Android des greffons de l'application, d'après `.dart_tool/package_config.json` (écrit par pub get) :
/// ce sont eux que Gradle fusionne dans celui de l'application.
List<File> _manifestesDesGreffons() {
  final configuration =
      jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map<String, dynamic>;
  final manifestes = <File>[];
  for (final paquet in (configuration['packages'] as List).cast<Map<String, dynamic>>()) {
    // rootUri d'un paquet hébergé n'a pas de « / » final : sans lui, resolve() remplacerait son dernier segment.
    final brut = paquet['rootUri'] as String;
    final racine = Uri.parse(brut.endsWith('/') ? brut : '$brut/');
    final absolue = racine.hasScheme ? racine : Uri.file('${Directory.current.path}/.dart_tool/').resolveUri(racine);
    final manifeste = File.fromUri(absolue.resolve('android/src/main/AndroidManifest.xml'));
    if (manifeste.existsSync()) manifestes.add(manifeste);
  }
  return manifestes;
}

void main() {
  final horsDebug = _sourceSets
      .listSync()
      .whereType<Directory>()
      .where((d) => d.uri.pathSegments.where((s) => s.isNotEmpty).last != 'debug')
      .toList();

  test('les jeux de sources hors debug examinés comprennent main et profile', () {
    final noms = horsDebug.map((d) => d.uri.pathSegments.where((s) => s.isNotEmpty).last).toSet();

    expect(noms, containsAll(['main', 'profile']));
  });

  for (final dossier in horsDebug) {
    final nom = dossier.uri.pathSegments.where((s) => s.isNotEmpty).last;

    test('$nom : le manifeste ne rouvre pas le trafic en clair', () {
      final manifeste = File('${dossier.path}/AndroidManifest.xml');
      if (!manifeste.existsSync()) return;
      final contenu = _sansCommentaires(manifeste.readAsStringSync());

      expect(contenu, isNot(matches(_clairAutorise)));
      expect(contenu, isNot(matches(_configurationReseau)),
          reason: 'une configuration de sécurité réseau hors debug : étendre ce test à son contenu');
    });

    test('$nom : aucune configuration de sécurité réseau n’y permet le clair', () {
      final xml = Directory('${dossier.path}/res/xml');
      if (!xml.existsSync()) return;
      for (final fichier in xml.listSync().whereType<File>()) {
        expect(_sansCommentaires(fichier.readAsStringSync()), isNot(matches(_clairPermisDansConfiguration)),
            reason: fichier.path);
      }
    });
  }

  test('targetSdk >= 28 : le clair est refusé par défaut, sans rien déclarer', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    final cible = RegExp(r'^\s*targetSdk\s*=\s*(\d+)', multiLine: true).firstMatch(gradle);

    expect(cible, isNotNull, reason: 'targetSdk doit être un nombre lisible ici pour que la règle soit vérifiable');
    expect(int.parse(cible!.group(1)!), greaterThanOrEqualTo(28));
  });

  test('aucun greffon ne rouvre le clair dans le manifeste fusionné', () {
    final manifestes = _manifestesDesGreffons();

    // Contrôle non vide : l'application embarque des greffons Android (géolocalisation, stockage sécurisé…).
    expect(manifestes.length, greaterThan(5));
    for (final fichier in manifestes) {
      final manifeste = _sansCommentaires(fichier.readAsStringSync());
      expect(manifeste, isNot(matches(_clairAutorise)), reason: fichier.path);
      expect(manifeste, isNot(matches(_configurationReseau)), reason: fichier.path);
    }
  });
}
