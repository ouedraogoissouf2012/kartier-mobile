import 'dart:async';

import '../../domain/services/minuteur.dart';

Stopwatch _chronometreDuSysteme() => Stopwatch();

/// Minuteur du système : le temps écoulé vient d'un chronomètre monotone (insensible aux changements
/// d'heure de l'appareil), les tics d'une minuterie périodique.
class MinuteurSysteme implements Minuteur {
  const MinuteurSysteme({Stopwatch Function() chronometre = _chronometreDuSysteme}) : _chronometre = chronometre;

  final Stopwatch Function() _chronometre;

  @override
  Chronometre demarrer(Duration intervalle) => _ChronometreSysteme(_chronometre()..start(), intervalle);
}

class _ChronometreSysteme implements Chronometre {
  _ChronometreSysteme(this._chrono, Duration intervalle) {
    _minuterie = Timer.periodic(intervalle, (_) {
      if (!_tics.isClosed) _tics.add(_chrono.elapsed);
    });
  }

  final Stopwatch _chrono;
  final _tics = StreamController<Duration>.broadcast();
  late final Timer _minuterie;

  @override
  Duration get ecoule => _chrono.elapsed;

  @override
  Stream<Duration> get tics => _tics.stream;

  @override
  void arreter() {
    if (_tics.isClosed) return;
    _minuterie.cancel();
    _chrono.stop();
    _tics.close();
  }
}
