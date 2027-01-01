import 'dart:convert';
import 'dart:developer' as developer;

import '../../../../core/hors_ligne/coffre_local.dart';
import '../../domain/entities/envoi_message.dart';
import '../../domain/repositories/file_envois.dart';

/// [FileEnvois] dans le coffre local chiffré (#15) : une entrée par envoi, clé = identifiant local
/// (tiré au hasard, sans donnée personnelle), valeur = l'envoi en JSON, chiffrée.
class FileEnvoisCoffre implements FileEnvois {
  const FileEnvoisCoffre(this._coffre);

  static const nomBoite = 'kartier_envois';

  final CoffreLocal _coffre;

  @override
  Future<List<EnvoiMessage>> charger() async {
    final boite = await _coffre.boite(nomBoite);
    final envois = <EnvoiMessage>[];
    final illisibles = <dynamic>[];
    for (final cle in boite.keys) {
      try {
        envois.add(EnvoiMessage.depuisJson(jsonDecode(boite.get(cle) ?? 'null')));
      } on FormatException catch (erreur, pile) {
        developer.log('envoi illisible écarté', name: 'kartier.envois', level: 900, error: erreur, stackTrace: pile);
        illisibles.add(cle);
      }
    }
    if (illisibles.isNotEmpty) await boite.deleteAll(illisibles);
    return envois..sort((a, b) => a.ordre.compareTo(b.ordre));
  }

  @override
  Future<void> enregistrer(EnvoiMessage envoi) async =>
      (await _coffre.boite(nomBoite)).put(envoi.idLocal, jsonEncode(envoi.versJson()));

  @override
  Future<void> retirer(String idLocal) async => (await _coffre.boite(nomBoite)).delete(idLocal);
}
