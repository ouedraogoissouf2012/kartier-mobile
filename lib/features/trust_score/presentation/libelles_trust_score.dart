import '../domain/entities/apercu_trust_score.dart';
import '../domain/entities/niveau_confiance.dart';
import '../domain/entities/trust_score.dart';

/// Textes du Trust Score présentés à l'utilisateur. Ils disent ce que le serveur a mesuré, et
/// rien de plus : un critère sans données n'a jamais de valeur affichée.
abstract final class LibellesTrustScore {
  /// Espace insécable : jamais de retour à la ligne avant « % ».
  static const _insecable = ' ';

  static String critere(CritereTrustScore critere) => switch (critere) {
        CritereTrustScore.note => 'Note des clients',
        CritereTrustScore.completion => 'Missions menées à terme',
        CritereTrustScore.tempsReponse => 'Rapidité de réponse',
        CritereTrustScore.verification => 'Compte vérifié',
        CritereTrustScore.litiges => 'Absence de litiges',
      };

  static String poids(int poids) => 'poids $poids$_insecable%';

  /// Valeur d'un critère (0 à 100, au dixième) : « 81,3 », ou « 80 » sans décimale inutile.
  static String valeurSur100(double valeur) {
    final dixiemes = (valeur * 10).round();
    final entier = dixiemes ~/ 10;
    final decimale = dixiemes % 10;
    return decimale == 0 ? '$entier' : '$entier,$decimale';
  }

  static String detail(FacteurTrustScore facteur) {
    if (facteur.critere == CritereTrustScore.verification) {
      return switch (facteur.valeur) {
        null => 'Information indisponible',
        100.0 => 'Oui, par l’équipe Kartier',
        _ => 'Pas encore vérifié',
      };
    }
    final observations = facteur.observations ?? 0;
    return switch (facteur.statut) {
      StatutFacteur.disponible =>
        '${valeurSur100(facteur.valeur!)} / 100 · ${_observations(facteur.critere, observations)}',
      StatutFacteur.insuffisant => observations == 0
          ? 'Aucune donnée pour l’instant'
          : 'Pas encore assez de données (${_observations(facteur.critere, observations)})',
      StatutFacteur.indisponible => 'Pas encore mesuré sur Kartier',
    };
  }

  static String explication(TrustScore trustScore) {
    if (!trustScore.estCalcule) {
      return 'Pas encore de score : il faut plus d’activité sur Kartier pour le calculer.';
    }
    if (trustScore.couverture >= 100) return 'Calculé sur l’ensemble des critères.';
    return 'Calculé sur ${trustScore.couverture}$_insecable% des critères : '
        'les autres manquent encore de données.';
  }

  /// Libellé de la jauge pour les lecteurs d'écran.
  static String jauge(int? score) => score == null
      ? 'Score de confiance : pas encore de score'
      : 'Score de confiance : $score sur 100';

  static String niveau(NiveauConfiance niveau) => switch (niveau) {
        NiveauConfiance.faible => 'Confiance faible',
        NiveauConfiance.moyen => 'Confiance moyenne',
        NiveauConfiance.eleve => 'Confiance élevée',
      };

  /// Texte du badge (#10) : le niveau, puis le score dont il est la lecture
  /// (« Confiance élevée · 85/100 ») ; sans score, ni niveau ni chiffre.
  static String badge(ApercuTrustScore apercu) => switch ((apercu.score, apercu.niveau)) {
        (final int score, final NiveauConfiance niveau) =>
          '${LibellesTrustScore.niveau(niveau)}$_insecable· $score/100',
        _ => 'Pas encore de score',
      };

  /// Le badge pour les lecteurs d'écran : le score « sur 100 », puis le niveau.
  static String badgeSemantique(ApercuTrustScore apercu) => switch ((apercu.score, apercu.niveau)) {
        (final int score, final NiveauConfiance niveau) =>
          '${jauge(score)}, ${LibellesTrustScore.niveau(niveau).toLowerCase()}',
        _ => jauge(null),
      };

  /// Seuils des niveaux, dits comme une lecture du score : le serveur ne publie aucun niveau.
  static String get reperesNiveaux =>
      'Lecture du score : confiance faible en dessous de ${NiveauConfiance.scoreMinMoyen}, '
      'moyenne de ${NiveauConfiance.scoreMinMoyen} à ${NiveauConfiance.scoreMaxMoyen}, '
      'élevée au-delà de ${NiveauConfiance.scoreMaxMoyen}.';

  /// Nombre d'observations avec son unité, accordée (le singulier vaut pour 0 et 1).
  static String _observations(CritereTrustScore critere, int nombre) {
    final pluriel = nombre > 1;
    return switch (critere) {
      CritereTrustScore.note => '$nombre avis',
      CritereTrustScore.completion =>
        pluriel ? '$nombre demandes clôturées' : '$nombre demande clôturée',
      CritereTrustScore.litiges => pluriel ? '$nombre prestations' : '$nombre prestation',
      CritereTrustScore.tempsReponse ||
      CritereTrustScore.verification =>
        pluriel ? '$nombre observations' : '$nombre observation',
    };
  }
}
