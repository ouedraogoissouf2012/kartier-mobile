import 'dart:developer' as developer;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'coffre_local.dart';

/// Données d'une session gardées sur l'appareil (#15) : copies des lectures, messages en attente
/// d'envoi. Elles appartiennent à un seul compte et disparaissent à la déconnexion.
abstract interface class DonneesLocales {
  /// Réserve les données locales à [idUtilisateur] : si elles appartenaient à un autre compte (ou à
  /// un compte inconnu), elles sont d'abord effacées. À appeler à chaque ouverture de session.
  Future<void> reserverA(String idUtilisateur);

  /// Efface tout : copies, file d'envoi, clé de chiffrement. À la déconnexion.
  ///
  /// Ne lève que si les données peuvent encore être lues (ni clé ni fichiers détruits) : l'isolement
  /// entre comptes n'est alors pas garanti.
  Future<void> purger();
}

/// Composant qui garde en mémoire une partie des données locales (file d'envoi…) : il l'oublie, et
/// abandonne ce qui est en cours, quand elles sont purgées.
abstract interface class Purgeable {
  Future<void> purger();
}

/// [DonneesLocales] du coffre chiffré : le propriétaire est noté dans le stockage sécurisé.
class DonneesLocalesCoffre implements DonneesLocales {
  DonneesLocalesCoffre({
    required CoffreLocal coffre,
    required FlutterSecureStorage stockage,
    List<Purgeable> memoires = const [],
  })  : _coffre = coffre,
        _stockage = stockage,
        _memoires = memoires;

  static const cleProprietaire = 'kartier_proprietaire_donnees_locales';

  final CoffreLocal _coffre;
  final FlutterSecureStorage _stockage;
  final List<Purgeable> _memoires;

  @override
  Future<void> reserverA(String idUtilisateur) async {
    if (await _stockage.read(key: cleProprietaire) == idUtilisateur) return;
    await purger();
    await _stockage.write(key: cleProprietaire, value: idUtilisateur);
  }

  /// Les mémoires d'abord (plus rien ne s'écrit ni ne s'envoie pour l'ancienne session), puis le
  /// coffre (clé puis fichiers), puis le propriétaire. Seul l'échec du coffre est relancé (voir
  /// [CoffreLocal.detruire]) : une mémoire en défaut ou un propriétaire resté noté ne rendent rien
  /// lisible (le prochain compte différent purgera de nouveau).
  @override
  Future<void> purger() async {
    for (final memoire in _memoires) {
      try {
        await memoire.purger();
      } catch (erreur, pile) {
        _journaliser('mémoire ${memoire.runtimeType} non purgée', erreur, pile);
      }
    }
    await _coffre.detruire();
    try {
      await _stockage.delete(key: cleProprietaire);
    } catch (erreur, pile) {
      _journaliser('propriétaire des données locales non effacé', erreur, pile);
    }
  }

  static void _journaliser(String message, Object erreur, StackTrace pile) =>
      developer.log(message, name: 'kartier.hors_ligne', level: 1000, error: erreur, stackTrace: pile);
}
