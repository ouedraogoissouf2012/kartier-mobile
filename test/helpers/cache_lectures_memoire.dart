import 'dart:convert';

import 'package:kartier_mobile/core/hors_ligne/cache_lectures.dart';

/// Instant de référence des copies locales des tests : 26/12/2026 à 14 h 05 UTC.
final instantCopieDeTest = DateTime.utc(2026, 12, 26, 14, 5);

/// Substitut en mémoire de [CacheLectures]. Comme le vrai coffre, il garde une copie JSON des données
/// (aucune référence partagée avec l'appelant) ; il date ses écritures par [maintenant] et peut
/// échouer sur demande.
class CacheLecturesMemoire implements CacheLectures {
  CacheLecturesMemoire({DateTime Function()? maintenant}) : maintenant = maintenant ?? (() => instantCopieDeTest);

  DateTime Function() maintenant;
  final Map<String, EntreeCache> entrees = {};
  final List<String> ecritures = [];
  final List<String> effacements = [];

  Object? erreurLecture;
  Object? erreurEcriture;

  /// Place une copie [json] sous [cle], datée de [le] (par défaut [instantCopieDeTest]).
  void deposer(String cle, Object? json, {DateTime? le}) {
    entrees[cle] = EntreeCache(json: jsonDecode(jsonEncode(json)), enregistreLe: le ?? instantCopieDeTest);
  }

  @override
  Future<EntreeCache?> lire(String cle) async {
    final erreur = erreurLecture;
    if (erreur != null) throw erreur;
    return entrees[cle];
  }

  @override
  Future<void> ecrire(String cle, Object? json) async {
    ecritures.add(cle);
    final erreur = erreurEcriture;
    if (erreur != null) throw erreur;
    entrees[cle] = EntreeCache(json: jsonDecode(jsonEncode(json)), enregistreLe: maintenant());
  }

  @override
  Future<void> effacer(String cle) async {
    effacements.add(cle);
    entrees.remove(cle);
  }
}
