import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:kartier_mobile/core/hors_ligne/coffre_local.dart';

// Pile réelle : hive_ce écrit de vrais fichiers dans un dossier temporaire ; seul le stockage sécurisé
// du système est simulé (FlutterSecureStorage.setMockInitialValues).

void main() {
  late Directory dossier;
  late Map<String, String> stockage;

  CoffreLocal nouveauCoffre() => CoffreLocal(
        cle: CleCoffre(const FlutterSecureStorage()),
        repertoire: () async => dossier.path,
        boites: const {'kartier_test_a', 'kartier_test_b'},
      );

  setUp(() async {
    dossier = await Directory.systemTemp.createTemp('coffre_local_test');
    stockage = <String, String>{};
    FlutterSecureStorage.setMockInitialValues(stockage);
  });

  tearDown(() async {
    await Hive.close();
    await dossier.delete(recursive: true);
  });

  group('CleCoffre', () {
    test('tirée une seule fois (appels croisés), 32 octets, gardée dans le stockage sécurisé', () async {
      final cle = CleCoffre(const FlutterSecureStorage());

      final (premiere, seconde) = await (cle.obtenir(), cle.obtenir()).wait;

      expect(premiere, hasLength(32));
      expect(seconde, premiere);
      expect(base64Decode(stockage[CleCoffre.nomDansLeStockage]!), premiere);
    });

    test('relue telle quelle par une autre instance (redémarrage de l’application)', () async {
      final premiere = await CleCoffre(const FlutterSecureStorage()).obtenir();

      expect(await CleCoffre(const FlutterSecureStorage()).obtenir(), premiere);
    });

    test('valeur illisible ou de mauvaise longueur dans le stockage : remplacée par une nouvelle clé', () async {
      stockage[CleCoffre.nomDansLeStockage] = base64Encode(List<int>.filled(16, 7));

      final cle = await CleCoffre(const FlutterSecureStorage()).obtenir();

      expect(cle, hasLength(32));
      expect(base64Decode(stockage[CleCoffre.nomDansLeStockage]!), cle);
    });

    test('deux tirages donnent deux clés différentes (aléa réel)', () async {
      final premiere = await CleCoffre(const FlutterSecureStorage()).obtenir();
      stockage.remove(CleCoffre.nomDansLeStockage);

      expect(await CleCoffre(const FlutterSecureStorage()).obtenir(), isNot(premiere));
    });
  });

  group('CoffreLocal', () {
    test('les valeurs sont chiffrées sur le disque, et relues après réouverture', () async {
      const secret = 'Rendez-vous à Cocody, 4 rue des Jardins';
      final coffre = nouveauCoffre();
      await (await coffre.boite('kartier_test_a')).put('message', secret);
      await Hive.close();

      final octets = await File('${dossier.path}/kartier_test_a.hive').readAsBytes();
      expect(latin1.decode(octets), isNot(contains('Cocody')));
      expect(utf8.decode(octets, allowMalformed: true), isNot(contains('Cocody')));

      final relu = await nouveauCoffre().boite('kartier_test_a');
      expect(relu.get('message'), secret);
    });

    test('deux appels croisés ouvrent une seule boîte', () async {
      final coffre = nouveauCoffre();

      final (a, b) = await (coffre.boite('kartier_test_a'), coffre.boite('kartier_test_a')).wait;

      expect(identical(a, b), isTrue);
    });

    test('boîte non déclarée : refusée (seules les boîtes connues sont détruites à la purge)', () async {
      expect(() => nouveauCoffre().boite('autre'), throwsArgumentError);
    });

    test('clé perdue (sauvegarde restaurée sur un autre appareil) : la boîte repart vide, sans plantage', () async {
      await (await nouveauCoffre().boite('kartier_test_a')).put('message', 'ancien');
      await Hive.close();
      stockage.remove(CleCoffre.nomDansLeStockage);

      final boite = await nouveauCoffre().boite('kartier_test_a');

      expect(boite.isEmpty, isTrue);
      await boite.put('message', 'nouveau');
      expect(boite.get('message'), 'nouveau');
    });

    test('détruire : clé effacée du stockage sécurisé et fichiers supprimés, ouverts ou non', () async {
      final coffre = nouveauCoffre();
      await (await coffre.boite('kartier_test_a')).put('cle', 'valeur');
      await (await coffre.boite('kartier_test_b')).put('cle', 'valeur');
      await (await coffre.boite('kartier_test_b')).close();

      await coffre.detruire();

      expect(stockage, isNot(contains(CleCoffre.nomDansLeStockage)));
      expect(File('${dossier.path}/kartier_test_a.hive').existsSync(), isFalse);
      expect(File('${dossier.path}/kartier_test_b.hive').existsSync(), isFalse);
    });

    group('destruction partielle : ne lève que si le contenu reste lisible', () {
      CoffreLocal coffreFragile({bool cleResiste = false, bool fichiersResistent = false}) => CoffreLocal(
            cle: CleCoffre(cleResiste ? const _StockageQuiGardeLaCle() : const FlutterSecureStorage()),
            repertoire: () async => dossier.path,
            boites: const {'kartier_test_a'},
            hive: fichiersResistent ? _HiveQuiGardeLesFichiers(Hive) : Hive,
          );

      Future<CoffreLocal> rempli({bool cleResiste = false, bool fichiersResistent = false}) async {
        final coffre = coffreFragile(cleResiste: cleResiste, fichiersResistent: fichiersResistent);
        await (await coffre.boite('kartier_test_a')).put('cle', 'valeur');
        return coffre;
      }

      test('clé détruite mais fichier resté : pas d’erreur (fichier illisible, remplacé à la réouverture)',
          () async {
        final coffre = await rempli(fichiersResistent: true);

        await coffre.detruire();

        expect(stockage, isNot(contains(CleCoffre.nomDansLeStockage)));
        expect(File('${dossier.path}/kartier_test_a.hive').existsSync(), isTrue);
        await Hive.close();
        expect((await nouveauCoffre().boite('kartier_test_a')).isEmpty, isTrue);
      });

      test('clé restée mais fichiers effacés : pas d’erreur (plus rien à lire)', () async {
        final coffre = await rempli(cleResiste: true);

        await coffre.detruire();

        expect(File('${dossier.path}/kartier_test_a.hive').existsSync(), isFalse);
      });

      test('clé ET fichier restés : l’erreur de la clé est relancée (isolement non garanti)', () async {
        final coffre = await rempli(cleResiste: true, fichiersResistent: true);

        await expectLater(coffre.detruire(), throwsA(isA<StateError>()));
      });
    });

    test('détruit pendant une ouverture : la boîte (ancienne clé) n’est pas rendue', () async {
      final hiveLent = _HiveLent(Hive);
      final coffre = CoffreLocal(
        cle: CleCoffre(const FlutterSecureStorage()),
        repertoire: () async => dossier.path,
        boites: const {'kartier_test_a'},
        hive: hiveLent,
      );

      final ouverture = coffre.boite('kartier_test_a');
      await hiveLent.ouvertureDemandee.future;
      await coffre.detruire();
      hiveLent.ouvrir.complete();

      await expectLater(ouverture, throwsStateError);
      expect(Hive.isBoxOpen('kartier_test_a'), isFalse);
    });

    test('après destruction, le coffre se rouvre vide avec une nouvelle clé', () async {
      final coffre = nouveauCoffre();
      await (await coffre.boite('kartier_test_a')).put('cle', 'valeur');
      final ancienneCle = stockage[CleCoffre.nomDansLeStockage];

      await coffre.detruire();
      final boite = await coffre.boite('kartier_test_a');

      expect(boite.isEmpty, isTrue);
      expect(stockage[CleCoffre.nomDansLeStockage], isNot(ancienneCle));
    });
  });
}

/// Stockage sécurisé dont l'effacement échoue (Keystore en panne).
class _StockageQuiGardeLaCle extends FlutterSecureStorage {
  const _StockageQuiGardeLaCle();

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      throw StateError('Keystore indisponible');
}

/// hive_ce réel dont la suppression de fichier échoue (fichier verrouillé) : seules les deux méthodes
/// appelées par le coffre sont redéfinies.
class _HiveQuiGardeLesFichiers implements HiveInterface {
  _HiveQuiGardeLesFichiers(this._vrai);

  final HiveInterface _vrai;

  @override
  Future<Box<E>> openBox<E>(
    String name, {
    HiveCipher? encryptionCipher,
    KeyComparator? keyComparator,
    CompactionStrategy? compactionStrategy,
    bool? crashRecovery,
    String? path,
    Uint8List? bytes,
    String? collection,
    List<int>? encryptionKey,
  }) =>
      _vrai.openBox<E>(name, encryptionCipher: encryptionCipher, path: path);

  @override
  Future<void> deleteBoxFromDisk(String name, {String? path}) async {
    await _vrai.box<dynamic>(name).close();
    throw const FileSystemException('fichier verrouillé');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// hive_ce réel dont l'ouverture attend le signal [ouvrir] (ouverture lente).
class _HiveLent implements HiveInterface {
  _HiveLent(this._vrai);

  final HiveInterface _vrai;
  final Completer<void> ouvertureDemandee = Completer<void>();
  final Completer<void> ouvrir = Completer<void>();

  @override
  Future<Box<E>> openBox<E>(
    String name, {
    HiveCipher? encryptionCipher,
    KeyComparator? keyComparator,
    CompactionStrategy? compactionStrategy,
    bool? crashRecovery,
    String? path,
    Uint8List? bytes,
    String? collection,
    List<int>? encryptionKey,
  }) async {
    if (!ouvertureDemandee.isCompleted) ouvertureDemandee.complete();
    await ouvrir.future;
    return _vrai.openBox<E>(name, encryptionCipher: encryptionCipher, path: path);
  }

  @override
  Future<void> deleteBoxFromDisk(String name, {String? path}) => _vrai.deleteBoxFromDisk(name, path: path);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
