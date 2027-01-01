import 'dart:async';

/// Exécution différée, injectée pour que les tests maîtrisent le temps (file d'envoi, #15).
abstract interface class Planificateur {
  /// Exécute [action] après [delai], sauf si la tâche rendue est annulée avant.
  TachePlanifiee planifier(Duration delai, void Function() action);
}

abstract interface class TachePlanifiee {
  void annuler();
}

/// [Planificateur] du système : un `Timer`.
class PlanificateurSysteme implements Planificateur {
  const PlanificateurSysteme();

  @override
  TachePlanifiee planifier(Duration delai, void Function() action) => _TacheTimer(Timer(delai, action));
}

class _TacheTimer implements TachePlanifiee {
  _TacheTimer(this._timer);

  final Timer _timer;

  @override
  void annuler() => _timer.cancel();
}
