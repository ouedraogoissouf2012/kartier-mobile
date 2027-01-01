import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:kartier_mobile/core/hors_ligne/coffre_local.dart';
import 'package:kartier_mobile/features/chat/data/repositories/file_envois_coffre.dart';
import 'package:kartier_mobile/features/chat/domain/entities/envoi_message.dart';

import '../fakes/envois_exemples.dart';

// Pile réelle : vrais fichiers hive_ce chiffrés dans un dossier temporaire.

void main() {
  late Directory dossier;
  late CoffreLocal coffre;
  late FileEnvoisCoffre file;

  CoffreLocal nouveauCoffre() => CoffreLocal(
        cle: CleCoffre(const FlutterSecureStorage()),
        repertoire: () async => dossier.path,
        boites: const {FileEnvoisCoffre.nomBoite},
      );

  setUp(() async {
    dossier = await Directory.systemTemp.createTemp('file_envois_test');
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    coffre = nouveauCoffre();
    file = FileEnvoisCoffre(coffre);
  });

  tearDown(() async {
    await Hive.close();
    await dossier.delete(recursive: true);
  });

  test('enregistrer puis charger : envois relus à l’identique, dans l’ordre de dépôt (pas celui des clés)',
      () async {
    final premier = envoiDeTest('z', ordre: 1);
    final second = envoiDeTest('a', ordre: 2, etat: EtatEnvoi.refuse, motifRefus: 'non', dejaVus: {'m1'});

    await file.enregistrer(second);
    await file.enregistrer(premier);

    expect(await file.charger(), [premier, second]);
  });

  test('survit à un redémarrage (nouvelle instance du coffre, même clé)', () async {
    await file.enregistrer(envoiDeTest('a', contenu: 'Je passe demain à Cocody'));
    await Hive.close();

    final relus = await FileEnvoisCoffre(nouveauCoffre()).charger();

    expect(relus.single.contenu, 'Je passe demain à Cocody');
  });

  test('le texte des messages en attente est chiffré sur le disque', () async {
    await file.enregistrer(envoiDeTest('a', contenu: 'Je passe demain à Cocody'));
    await Hive.close();

    final octets = await File('${dossier.path}/${FileEnvoisCoffre.nomBoite}.hive').readAsBytes();
    expect(latin1.decode(octets), isNot(contains('Cocody')));
  });

  test('enregistrer remplace l’envoi de même identifiant ; retirer le supprime', () async {
    await file.enregistrer(envoiDeTest('a'));
    await file.enregistrer(envoiDeTest('a', etat: EtatEnvoi.enCours));
    expect((await file.charger()).single.etat, EtatEnvoi.enCours);

    await file.retirer('a');
    expect(await file.charger(), isEmpty);
  });

  test('entrée illisible (autre version, fichier abîmé) : écartée et supprimée, les autres relues', () async {
    final boite = await coffre.boite(FileEnvoisCoffre.nomBoite);
    await boite.put('abime', jsonEncode({'idLocal': 'abime'}));
    await boite.put('texte', 'pas du json');
    await file.enregistrer(envoiDeTest('a'));

    expect((await file.charger()).map((e) => e.idLocal), ['a']);
    expect(boite.keys, ['a']);
  });
}
