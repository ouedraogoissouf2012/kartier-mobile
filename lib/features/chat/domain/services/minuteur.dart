/// Mesure le temps d'un enregistrement.
abstract class Minuteur {
  /// Démarre un chronomètre qui signale le temps écoulé toutes les [intervalle].
  Chronometre demarrer(Duration intervalle);
}

abstract class Chronometre {
  /// Temps écoulé depuis le démarrage, mesuré (et non compté en tics) ; figé une fois arrêté.
  Duration get ecoule;

  /// Le temps écoulé, à chaque intervalle.
  Stream<Duration> get tics;

  /// Plus aucun tic ; le flux se ferme. Sans effet la seconde fois.
  void arreter();
}
