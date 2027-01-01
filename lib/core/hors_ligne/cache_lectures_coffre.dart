import 'dart:convert';

import 'cache_lectures.dart';
import 'coffre_local.dart';

/// [CacheLectures] dans le coffre local chiffré (#15) : une entrée par clé, enveloppe JSON
/// `{format, le, json}` chiffrée.
///
/// `format` change quand l'enveloppe change : une enveloppe d'une autre version est ignorée (et
/// effacée) au lieu d'être mal relue. Le contenu (`json`) est la réponse du serveur telle quelle :
/// un changement de son décodage est traité par le lecteur, qui efface une copie indécodable.
class CacheLecturesCoffre implements CacheLectures {
  CacheLecturesCoffre(this._coffre, {DateTime Function()? maintenant}) : _maintenant = maintenant ?? DateTime.now;

  static const nomBoite = 'kartier_cache';
  static const format = 1;

  final CoffreLocal _coffre;
  final DateTime Function() _maintenant;

  @override
  Future<EntreeCache?> lire(String cle) async {
    final boite = await _coffre.boite(nomBoite);
    final brut = boite.get(cle);
    if (brut == null) return null;
    final entree = _deballer(brut);
    if (entree == null) await boite.delete(cle);
    return entree;
  }

  @override
  Future<void> ecrire(String cle, Object? json) async {
    final enveloppe = jsonEncode({
      'format': format,
      'le': _maintenant().toUtc().toIso8601String(),
      'json': json,
    });
    await (await _coffre.boite(nomBoite)).put(cle, enveloppe);
  }

  @override
  Future<void> effacer(String cle) async => (await _coffre.boite(nomBoite)).delete(cle);

  static EntreeCache? _deballer(String brut) {
    final Object? enveloppe;
    try {
      enveloppe = jsonDecode(brut);
    } on FormatException {
      return null;
    }
    if (enveloppe is! Map<String, dynamic> || enveloppe['format'] != format) return null;
    final le = enveloppe['le'];
    final enregistreLe = le is String ? DateTime.tryParse(le) : null;
    if (enregistreLe == null || !enveloppe.containsKey('json')) return null;
    return EntreeCache(json: enveloppe['json'], enregistreLe: enregistreLe.toUtc());
  }
}
