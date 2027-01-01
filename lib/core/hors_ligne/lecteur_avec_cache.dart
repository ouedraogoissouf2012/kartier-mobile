import 'dart:developer' as developer;

import 'package:dio/dio.dart';

import '../error/failures.dart';
import '../network/failure_depuis_dio.dart';
import 'cache_lectures.dart';
import 'lecture.dart';

/// Lecture « réseau d'abord, copie locale en repli » (#15).
///
/// Le serveur fait autorité : sa réponse est toujours préférée, et enregistrée telle quelle (JSON
/// décodé) pour la prochaine fois. Quand il est indisponible (pas de réseau, erreur 5xx, réponse
/// inexploitable), la dernière copie enregistrée est rendue avec sa date, pour que l'écran affiche
/// « hors ligne · données du … ». Un refus du serveur (401, 403, 404, 400…) n'est jamais masqué par
/// une copie : la ressource n'est plus accessible, la copie serait trompeuse.
///
/// Pas de synchronisation incrémentale : le backend n'expose aucune lecture « modifié depuis »
/// (ni paramètre `since`, ni curseur), chaque lecture remplace donc la copie entière.
class LecteurAvecCache {
  const LecteurAvecCache(this._cache);

  final CacheLectures _cache;

  /// Lit [cle] : [serveur] rend le corps JSON décodé de la réponse (il peut lever une DioException
  /// ou une [Failure]), [decoder] le transforme en entités et lève si sa forme est inattendue.
  ///
  /// Lève la [Failure] de l'échec quand aucune copie lisible ne peut la remplacer.
  Future<Lecture<T>> lire<T>({
    required String cle,
    required Future<Object?> Function() serveur,
    required T Function(Object? json) decoder,
  }) async {
    final Object? json;
    try {
      json = await serveur();
    } on DioException catch (erreur) {
      return _repli(cle, failureDepuisDio(erreur), decoder);
    } on Failure catch (echec) {
      return _repli(cle, echec, decoder);
    }

    final T donnees;
    try {
      donnees = decoder(json);
    } catch (erreur, pile) {
      // Réponse inexploitable (portail captif, contrat changé) : jamais enregistrée. La copie la
      // remplace si elle existe ; sinon l'anomalie d'origine remonte, pour être signalée.
      _journaliser('réponse du serveur inexploitable pour « $cle »', erreur, pile);
      final copie = await _copieLisible(cle, decoder);
      if (copie == null) rethrow;
      return Lecture(copie.donnees, DuCache(enregistreLe: copie.le, cause: CauseIndisponibilite.serveurIndisponible));
    }

    await _enregistrer(cle, json);
    return Lecture(donnees);
  }

  Future<Lecture<T>> _repli<T>(String cle, Failure echec, T Function(Object? json) decoder) async {
    final cause = _causeIndisponibilite(echec);
    if (cause == null) throw echec;
    final copie = await _copieLisible(cle, decoder);
    if (copie == null) throw echec;
    return Lecture(copie.donnees, DuCache(enregistreLe: copie.le, cause: cause));
  }

  static CauseIndisponibilite? _causeIndisponibilite(Failure echec) => switch (echec) {
        NetworkFailure() => CauseIndisponibilite.horsLigne,
        ServerFailure() => CauseIndisponibilite.serveurIndisponible,
        _ => null,
      };

  /// La copie [cle] décodée, ou `null` : absente, coffre illisible, ou format qui ne se décode plus
  /// (application mise à jour) — elle est alors effacée.
  Future<({T donnees, DateTime le})?> _copieLisible<T>(String cle, T Function(Object? json) decoder) async {
    final EntreeCache? entree;
    try {
      entree = await _cache.lire(cle);
    } catch (erreur, pile) {
      _journaliser('copie locale « $cle » illisible', erreur, pile);
      return null;
    }
    if (entree == null) return null;
    try {
      return (donnees: decoder(entree.json), le: entree.enregistreLe);
    } catch (erreur, pile) {
      _journaliser('copie locale « $cle » au format périmé : effacée', erreur, pile);
      try {
        await _cache.effacer(cle);
      } catch (_) {
        // Sans conséquence : la copie sera remplacée à la prochaine lecture réussie.
      }
      return null;
    }
  }

  /// Une copie qui ne s'écrit pas (disque plein, coffre indisponible) ne fait pas échouer la
  /// lecture : l'écran a ses données, seul le repli hors ligne est perdu.
  Future<void> _enregistrer(String cle, Object? json) async {
    try {
      await _cache.ecrire(cle, json);
    } catch (erreur, pile) {
      _journaliser('copie locale « $cle » non enregistrée', erreur, pile);
    }
  }

  static void _journaliser(String message, Object erreur, StackTrace pile) =>
      developer.log(message, name: 'kartier.hors_ligne', level: 900, error: erreur, stackTrace: pile);
}
