import 'package:kartier_mobile/core/hors_ligne/donnees_locales.dart';

/// Substitut de [DonneesLocales] : journalise les réservations et purges, peut échouer sur demande.
class DonneesLocalesMemoire implements DonneesLocales {
  final List<String> journal = [];
  Object? erreurReservation;
  Object? erreurPurge;

  @override
  Future<void> reserverA(String idUtilisateur) async {
    journal.add('réservées à $idUtilisateur');
    final erreur = erreurReservation;
    if (erreur != null) throw erreur;
  }

  @override
  Future<void> purger() async {
    journal.add('purgées');
    final erreur = erreurPurge;
    if (erreur != null) throw erreur;
  }
}
