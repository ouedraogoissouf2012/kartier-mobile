/// Lecture du Trust Score en trois niveaux, propre à l'application (#10).
///
/// Le serveur ne publie que le score, de 0 à 100 ; il ne définit aucun niveau. Les seuils sont
/// ceux de l'issue #10 (« rouge < 40, orange 40-70, vert > 70 ») : une lecture du score pour
/// le rendre parlant d'un coup d'œil, à présenter comme telle, jamais comme une donnée du
/// serveur. Ils sont publiés ici pour que l'écran les explique sans les recopier.
enum NiveauConfiance {
  /// Score de 0 à 39.
  faible,

  /// Score de 40 à 70, bornes comprises.
  moyen,

  /// Score de 71 à 100.
  eleve;

  /// Plus petit score d'un niveau [moyen] ; en dessous, le niveau est [faible].
  static const scoreMinMoyen = 40;

  /// Plus grand score d'un niveau [moyen] ; au-delà, le niveau est [eleve].
  static const scoreMaxMoyen = 70;

  /// Niveau d'un score de 0 à 100. Lève une [RangeError] hors de cet intervalle : un score
  /// impossible n'a pas de niveau.
  static NiveauConfiance duScore(int score) {
    RangeError.checkValueInInterval(score, 0, 100, 'score');
    if (score < scoreMinMoyen) return faible;
    if (score <= scoreMaxMoyen) return moyen;
    return eleve;
  }
}
