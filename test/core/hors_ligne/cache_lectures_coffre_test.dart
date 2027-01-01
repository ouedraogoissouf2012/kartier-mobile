import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:kartier_mobile/core/hors_ligne/cache_lectures_coffre.dart';
import 'package:kartier_mobile/core/hors_ligne/coffre_local.dart';

void main() {
  late Directory dossier;
  late CoffreLocal coffre;
  late DateTime maintenant;
  late CacheLecturesCoffre cache;

  setUp(() async {
    dossier = await Directory.systemTemp.createTemp('cache_lectures_test');
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    coffre = CoffreLocal(
      cle: CleCoffre(const FlutterSecureStorage()),
      repertoire: () async => dossier.path,
      boites: const {CacheLecturesCoffre.nomBoite},
    );
    maintenant = DateTime.utc(2026, 12, 26, 14, 5);
    cache = CacheLecturesCoffre(coffre, maintenant: () => maintenant);
  });

  tearDown(() async {
    await Hive.close();
    await dossier.delete(recursive: true);
  });

  test('écrit puis relit le JSON tel quel, daté de l’instant d’écriture (UTC)', () async {
    final json = [
      {'id': 'd1', 'titre': 'Fuite', 'latitude': 5.35, 'prestataireId': null},
    ];

    await cache.ecrire('demandes.mes', json);
    final entree = await cache.lire('demandes.mes');

    expect(entree!.json, json);
    expect(entree.enregistreLe, DateTime.utc(2026, 12, 26, 14, 5));
    expect(entree.enregistreLe.isUtc, isTrue);
  });

  test('instant local converti en UTC à l’écriture (horloge d’un appareil hors UTC)', () async {
    maintenant = DateTime.utc(2027, 1, 2, 8, 30).toLocal();

    await cache.ecrire('profil.moi', {'id': 'u1'});

    expect((await cache.lire('profil.moi'))!.enregistreLe, DateTime.utc(2027, 1, 2, 8, 30));
    // Écrite avec son fuseau (« Z ») : relue au même instant quel que soit le fuseau de l'appareil.
    final brut = (await coffre.boite(CacheLecturesCoffre.nomBoite)).get('profil.moi')!;
    expect(jsonDecode(brut)['le'], '2027-01-02T08:30:00.000Z');
  });

  test('une nouvelle écriture remplace la copie et sa date', () async {
    await cache.ecrire('chat.conversations', ['a']);
    maintenant = DateTime.utc(2026, 12, 27);
    await cache.ecrire('chat.conversations', ['b']);

    final entree = await cache.lire('chat.conversations');
    expect(entree!.json, ['b']);
    expect(entree.enregistreLe, DateTime.utc(2026, 12, 27));
  });

  test('clé absente : null', () async {
    expect(await cache.lire('inconnue'), isNull);
  });

  test('effacer : la copie disparaît', () async {
    await cache.ecrire('demandes.recues', []);

    await cache.effacer('demandes.recues');

    expect(await cache.lire('demandes.recues'), isNull);
  });

  test('copie relue après redémarrage (nouvelle instance, même coffre)', () async {
    await cache.ecrire('demandes.mes', ['Fuite']);
    await Hive.close();

    final relu = await CacheLecturesCoffre(
      CoffreLocal(
        cle: CleCoffre(const FlutterSecureStorage()),
        repertoire: () async => dossier.path,
        boites: const {CacheLecturesCoffre.nomBoite},
      ),
    ).lire('demandes.mes');

    expect(relu!.json, ['Fuite']);
  });

  group('enveloppe illisible : traitée comme absente et effacée', () {
    for (final (cas, brut) in [
      ('texte non JSON', 'pas du json'),
      ('format d’une autre version', jsonEncode({'format': 99, 'le': '2026-12-26T14:05:00.000Z', 'json': []})),
      ('date absente', jsonEncode({'format': CacheLecturesCoffre.format, 'json': []})),
      ('date illisible', jsonEncode({'format': CacheLecturesCoffre.format, 'le': 'hier', 'json': []})),
      ('pas un objet', jsonEncode([1, 2])),
    ]) {
      test(cas, () async {
        await (await coffre.boite(CacheLecturesCoffre.nomBoite)).put('demandes.mes', brut);

        expect(await cache.lire('demandes.mes'), isNull);
        expect((await coffre.boite(CacheLecturesCoffre.nomBoite)).containsKey('demandes.mes'), isFalse);
      });
    }
  });
}
