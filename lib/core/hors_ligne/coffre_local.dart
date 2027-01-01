import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_ce/hive_ce.dart';

/// Clé AES-256 du coffre local (#15).
///
/// Tirée au hasard (`Random.secure`) à la première utilisation et gardée dans le stockage sécurisé
/// du système (Keystore Android, trousseau iOS), jamais en clair sur le disque. Une sauvegarde
/// Android restaurée sur un autre appareil emporte les fichiers chiffrés mais pas la clé, liée au
/// Keystore d'origine : les copies y sont illisibles, donc inutilisables.
class CleCoffre {
  CleCoffre(this._stockage, {Random? aleatoire}) : _aleatoire = aleatoire ?? Random.secure();

  static const nomDansLeStockage = 'kartier_cle_coffre_local';
  static const longueur = 32;

  final FlutterSecureStorage _stockage;
  final Random _aleatoire;
  Future<List<int>>? _enCours;

  /// La clé, tirée si elle est absente ou illisible. Des appels croisés partagent le même tirage :
  /// deux clés différentes rendraient la première écriture illisible.
  Future<List<int>> obtenir() async {
    final dejaLance = _enCours;
    if (dejaLance != null) return dejaLance;
    final lecture = _lireOuTirer();
    _enCours = lecture;
    try {
      return await lecture;
    } catch (_) {
      // Stockage sécurisé en panne : le prochain appel retentera.
      if (identical(_enCours, lecture)) _enCours = null;
      rethrow;
    }
  }

  /// Efface la clé : les fichiers chiffrés avec elle deviennent illisibles.
  Future<void> detruire() async {
    _enCours = null;
    await _stockage.delete(key: nomDansLeStockage);
  }

  Future<List<int>> _lireOuTirer() async {
    final enregistree = _decoder(await _stockage.read(key: nomDansLeStockage));
    if (enregistree != null) return enregistree;
    final cle = List<int>.generate(longueur, (_) => _aleatoire.nextInt(256), growable: false);
    await _stockage.write(key: nomDansLeStockage, value: base64Encode(cle));
    return cle;
  }

  static List<int>? _decoder(String? valeur) {
    if (valeur == null) return null;
    try {
      final octets = base64Decode(valeur);
      return octets.length == longueur ? octets : null;
    } on FormatException {
      return null;
    }
  }
}

/// Coffre local chiffré (#15) : les boîtes hive_ce de l'application (copies des lectures, file
/// d'envoi des messages), chiffrées en AES-256 avec la [CleCoffre].
///
/// Chaque valeur est chiffrée (AES-256-CBC, vecteur d'initialisation aléatoire par écriture) ; les
/// clés des entrées ne le sont pas : ce sont des noms logiques ou des identifiants tirés au hasard,
/// jamais une donnée personnelle. Les boîtes sont ouvertes à la première utilisation, pas au
/// démarrage de l'application.
class CoffreLocal {
  CoffreLocal({
    required CleCoffre cle,
    required Future<String> Function() repertoire,
    required Set<String> boites,
    HiveInterface? hive,
  })  : _cle = cle,
        _repertoire = repertoire,
        _noms = boites,
        _hive = hive ?? Hive;

  final CleCoffre _cle;
  final Future<String> Function() _repertoire;
  final Set<String> _noms;
  final HiveInterface _hive;
  final Map<String, Future<Box<String>>> _ouvertures = {};

  /// Change à chaque destruction : une boîte dont l'ouverture a commencé avant n'est pas rendue (elle
  /// porterait l'ancienne clé).
  int _generation = 0;

  /// La boîte [nom], ouverte au premier appel. Seules les boîtes déclarées à la construction sont
  /// permises : ce sont elles que [detruire] efface.
  Future<Box<String>> boite(String nom) {
    if (!_noms.contains(nom)) throw ArgumentError.value(nom, 'nom', 'boîte non déclarée dans le coffre');
    final dejaLancee = _ouvertures[nom];
    if (dejaLancee != null) return dejaLancee;
    final ouverture = _ouvrir(nom);
    _ouvertures[nom] = ouverture;
    ouverture.then<void>((_) {}, onError: (Object _) {
      if (identical(_ouvertures[nom], ouverture)) _ouvertures.remove(nom);
    });
    return ouverture;
  }

  /// Efface tout le coffre : la clé d'abord (le contenu devient illisible même si un fichier
  /// résiste), puis les fichiers des boîtes, ouvertes ou non. Le coffre reste utilisable : il se
  /// rouvre vide, avec une nouvelle clé.
  ///
  /// Ne lève que si le contenu peut encore être lu : clé ET fichier non détruits. Une clé détruite
  /// suffit (un fichier restant est illisible, puis remplacé à la réouverture) ; des fichiers tous
  /// effacés aussi.
  Future<void> detruire() async {
    _ouvertures.clear();
    _generation++;
    Object? echecCle;
    StackTrace? pileCle;
    try {
      await _cle.detruire();
    } catch (erreur, pile) {
      echecCle = erreur;
      pileCle = pile;
      _journaliser('clé du coffre non détruite', erreur, pile);
    }
    var fichiersEffaces = true;
    final dossier = await _repertoire();
    for (final nom in _noms) {
      try {
        await _hive.deleteBoxFromDisk(nom, path: dossier);
      } catch (erreur, pile) {
        fichiersEffaces = false;
        _journaliser('boîte « $nom » non supprimée', erreur, pile);
      }
    }
    if (echecCle != null && !fichiersEffaces) Error.throwWithStackTrace(echecCle, pileCle!);
  }

  Future<Box<String>> _ouvrir(String nom) async {
    final generation = _generation;
    final boite = await _ouvrirAvecReprise(nom);
    if (generation != _generation) {
      await boite.close();
      throw StateError('coffre détruit pendant l’ouverture de « $nom »');
    }
    return boite;
  }

  Future<Box<String>> _ouvrirAvecReprise(String nom) async {
    final chiffrement = HiveAesCipher(await _cle.obtenir());
    final dossier = await _repertoire();
    try {
      // Une fin de fichier tronquée (application tuée pendant une écriture) est réparée par la
      // reprise après incident de hive_ce, sans perte des entrées complètes.
      return await _hive.openBox<String>(nom, encryptionCipher: chiffrement, path: dossier);
    } catch (erreur, pile) {
      // Fichier illisible en entier : clé qui ne lui correspond pas (clé perdue, sauvegarde restaurée
      // sur un autre appareil ; hive_ce lève alors une HiveError) ou fichier endommagé. Son contenu
      // est perdu de toute façon : repartir d'une boîte vide plutôt que de perdre le mode hors ligne.
      _journaliser('boîte « $nom » illisible : recréée vide', erreur, pile);
      await _hive.deleteBoxFromDisk(nom, path: dossier);
      return _hive.openBox<String>(nom, encryptionCipher: chiffrement, path: dossier);
    }
  }

  static void _journaliser(String message, Object erreur, StackTrace pile) =>
      developer.log(message, name: 'kartier.hors_ligne', level: 900, error: erreur, stackTrace: pile);
}
