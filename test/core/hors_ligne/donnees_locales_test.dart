import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:kartier_mobile/core/hors_ligne/coffre_local.dart';
import 'package:kartier_mobile/core/hors_ligne/donnees_locales.dart';

class _MemoireEspionne implements Purgeable {
  _MemoireEspionne(this.journal, this.nom, {this.erreur});

  final List<String> journal;
  final String nom;
  final Object? erreur;

  @override
  Future<void> purger() async {
    journal.add(nom);
    final e = erreur;
    if (e != null) throw e;
  }
}

void main() {
  late Directory dossier;
  late Map<String, String> stockage;
  late CoffreLocal coffre;
  late List<String> journal;

  DonneesLocalesCoffre donnees({List<Purgeable>? memoires}) => DonneesLocalesCoffre(
        coffre: coffre,
        stockage: const FlutterSecureStorage(),
        memoires: memoires ?? [_MemoireEspionne(journal, 'file d’envoi')],
      );

  Future<void> ecrireDansLeCoffre() async => (await coffre.boite('kartier_cache')).put('demandes.mes', '[]');

  bool fichierPresent() => File('${dossier.path}/kartier_cache.hive').existsSync();

  setUp(() async {
    dossier = await Directory.systemTemp.createTemp('donnees_locales_test');
    stockage = <String, String>{};
    FlutterSecureStorage.setMockInitialValues(stockage);
    coffre = CoffreLocal(
      cle: CleCoffre(const FlutterSecureStorage()),
      repertoire: () async => dossier.path,
      boites: const {'kartier_cache'},
    );
    journal = [];
  });

  tearDown(() async {
    await Hive.close();
    await dossier.delete(recursive: true);
  });

  group('reserverA', () {
    test('même compte que le propriétaire : rien n’est effacé', () async {
      stockage[DonneesLocalesCoffre.cleProprietaire] = 'u-awa';
      await ecrireDansLeCoffre();

      await donnees().reserverA('u-awa');

      expect(journal, isEmpty);
      expect((await coffre.boite('kartier_cache')).get('demandes.mes'), '[]');
    });

    test('autre compte : tout est effacé (mémoires, clé, fichiers), puis le nouveau propriétaire est noté',
        () async {
      stockage[DonneesLocalesCoffre.cleProprietaire] = 'u-awa';
      await ecrireDansLeCoffre();
      final ancienneCle = stockage[CleCoffre.nomDansLeStockage];

      await donnees().reserverA('u-yao');

      expect(journal, ['file d’envoi']);
      expect(fichierPresent(), isFalse);
      expect(stockage[CleCoffre.nomDansLeStockage], isNot(ancienneCle));
      expect(stockage[DonneesLocalesCoffre.cleProprietaire], 'u-yao');
      expect((await coffre.boite('kartier_cache')).isEmpty, isTrue);
    });

    test('propriétaire inconnu (première ouverture) : purge par prudence, puis propriétaire noté', () async {
      await donnees().reserverA('u-awa');

      expect(journal, ['file d’envoi']);
      expect(stockage[DonneesLocalesCoffre.cleProprietaire], 'u-awa');
    });
  });

  group('purger', () {
    test('mémoires d’abord, puis clé et fichiers du coffre, puis propriétaire', () async {
      stockage[DonneesLocalesCoffre.cleProprietaire] = 'u-awa';
      await ecrireDansLeCoffre();

      await donnees(memoires: [_MemoireEspionne(journal, 'a'), _MemoireEspionne(journal, 'b')]).purger();

      expect(journal, ['a', 'b']);
      expect(stockage, isEmpty, reason: 'ni clé de chiffrement ni propriétaire ne doivent rester');
      expect(fichierPresent(), isFalse);
    });

    test('une mémoire qui échoue n’empêche pas d’effacer le reste, et ne fait pas échouer la purge', () async {
      stockage[DonneesLocalesCoffre.cleProprietaire] = 'u-awa';
      await ecrireDansLeCoffre();

      await donnees(memoires: [
        _MemoireEspionne(journal, 'a', erreur: StateError('panne')),
        _MemoireEspionne(journal, 'b'),
      ]).purger();

      expect(journal, ['a', 'b']);
      expect(stockage, isEmpty);
      expect(fichierPresent(), isFalse);
    });
  });
}
