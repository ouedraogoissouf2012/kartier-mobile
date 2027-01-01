import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/chat/data/services/fichiers_vocaux_cache.dart';

void main() {
  late Directory cache;
  late FichiersVocauxCache fichiers;

  String sousDossier(String nom) => '${cache.path}${Platform.pathSeparator}messages-vocaux${Platform.pathSeparator}$nom';

  setUp(() {
    cache = Directory.systemTemp.createTempSync('kartier-cache-');
    fichiers = FichiersVocauxCache(racine: () async => cache);
  });

  tearDown(() {
    if (cache.existsSync()) cache.deleteSync(recursive: true);
  });

  group('nouvelEnregistrement', () {
    test('fichier M4A à créer dans le cache privé, répertoire prêt', () async {
      final chemin = await fichiers.nouvelEnregistrement();

      expect(File(chemin).parent.path, sousDossier('enregistrements'));
      expect(chemin, endsWith('.m4a'));
      expect(Directory(sousDossier('enregistrements')).existsSync(), isTrue);
      expect(File(chemin).existsSync(), isFalse, reason: 'l’enregistreur crée lui-même le fichier');
    });

    test('chaque enregistrement a son propre fichier', () async {
      final chemins = {for (var i = 0; i < 20; i++) await fichiers.nouvelEnregistrement()};

      expect(chemins, hasLength(20));
    });
  });

  group('ecrireEcoute', () {
    test('écrit les octets exacts dans le cache des écoutes et rend le chemin', () async {
      final octets = Uint8List.fromList([0, 1, 2, 0x0D, 0x0A, 255]);

      final chemin = await fichiers.ecrireEcoute(octets);

      expect(File(chemin).parent.path, sousDossier('ecoutes'));
      expect(File(chemin).readAsBytesSync(), octets);
    });

    test('deux écoutes ne s’écrasent pas', () async {
      final a = await fichiers.ecrireEcoute(Uint8List.fromList([1]));
      final b = await fichiers.ecrireEcoute(Uint8List.fromList([2]));

      expect(a, isNot(b));
      expect(File(a).readAsBytesSync(), [1]);
      expect(File(b).readAsBytesSync(), [2]);
    });
  });

  group('taille', () {
    test('taille du fichier ; 0 s’il n’existe pas', () async {
      final chemin = await fichiers.ecrireEcoute(Uint8List(1234));

      expect(await fichiers.taille(chemin), 1234);
      expect(await fichiers.taille('${sousDossier('ecoutes')}${Platform.pathSeparator}absent.m4a'), 0);
    });
  });

  group('effacer', () {
    test('efface le fichier', () async {
      final chemin = await fichiers.ecrireEcoute(Uint8List(10));

      await fichiers.effacer(chemin);

      expect(File(chemin).existsSync(), isFalse);
    });

    test('fichier déjà absent : sans erreur', () async {
      final chemin = await fichiers.nouvelEnregistrement();

      await fichiers.effacer(chemin);
    });

    test('hors du répertoire des messages vocaux : refusé, rien n’est effacé', () async {
      final etranger = File('${cache.path}${Platform.pathSeparator}autre.txt')..writeAsStringSync('à garder');
      final detour = '${sousDossier('ecoutes')}${Platform.pathSeparator}..${Platform.pathSeparator}..'
          '${Platform.pathSeparator}autre.txt';

      await expectLater(fichiers.effacer(etranger.path), throwsArgumentError);
      await expectLater(fichiers.effacer(detour), throwsArgumentError);
      expect(etranger.existsSync(), isTrue);
    });
  });

  group('purger', () {
    test('efface enregistrements et écoutes, rien d’autre', () async {
      final ecoute = await fichiers.ecrireEcoute(Uint8List(10));
      final enregistrement = await fichiers.nouvelEnregistrement();
      File(enregistrement).writeAsBytesSync([1, 2, 3]);
      final voisin = File('${cache.path}${Platform.pathSeparator}voisin.txt')..writeAsStringSync('à garder');

      await fichiers.purger();

      expect(File(ecoute).existsSync(), isFalse);
      expect(File(enregistrement).existsSync(), isFalse);
      expect(Directory('${cache.path}${Platform.pathSeparator}messages-vocaux').existsSync(), isFalse);
      expect(voisin.existsSync(), isTrue);
    });

    test('purge en échec : rapportée à qui l’a demandée, les fichiers suivants restent possibles', () async {
      var appels = 0;
      final fragile = FichiersVocauxCache(racine: () async {
        if (appels++ == 0) throw const FileSystemException('répertoire verrouillé');
        return cache;
      });

      await expectLater(fragile.purger(), throwsA(isA<FileSystemException>()));
      final chemin = await fragile.nouvelEnregistrement();

      expect(File(chemin).parent.existsSync(), isTrue);
    });

    test('rien à purger : sans erreur', () async {
      await fichiers.purger();
      await fichiers.purger();
    });

    test('un fichier demandé pendant la purge attend sa fin et n’est pas emporté par elle', () async {
      // La purge est retenue (sa racine ne répond pas encore) : l'ordre ne dépend pas des entrées-sorties.
      final retenue = Completer<void>();
      var appels = 0;
      final lente = FichiersVocauxCache(racine: () async {
        if (appels++ == 0) await retenue.future;
        return cache;
      });
      await FichiersVocauxCache(racine: () async => cache).ecrireEcoute(Uint8List(10));

      final purge = lente.purger();
      final enregistrement = lente.nouvelEnregistrement();
      final ecoute = lente.ecrireEcoute(Uint8List.fromList([9]));
      var rendu = false;
      unawaited(enregistrement.then((_) => rendu = true));
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(rendu, isFalse, reason: 'la création attend la fin de la purge');

      retenue.complete();
      await purge;
      final chemin = await enregistrement;
      File(chemin).writeAsBytesSync([1, 2, 3]);

      expect(File(chemin).readAsBytesSync(), [1, 2, 3]);
      expect(File(await ecoute).readAsBytesSync(), [9]);
    });
  });
}
