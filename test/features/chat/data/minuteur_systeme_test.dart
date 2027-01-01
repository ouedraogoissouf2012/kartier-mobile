import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/chat/data/services/minuteur_systeme.dart';

// Temps simulé : le chronomètre de test suit l'horloge de fakeAsync (`clock.stopwatch()`), comme le
// `Stopwatch` monotone du système le fait en production.
MinuteurSysteme _minuteurSimule() => MinuteurSysteme(chronometre: () => clock.stopwatch());

void main() {
  test('signale le temps écoulé à chaque intervalle', () {
    fakeAsync((temps) {
      final chrono = _minuteurSimule().demarrer(const Duration(milliseconds: 100));
      final tics = <Duration>[];
      chrono.tics.listen(tics.add);

      temps.elapse(const Duration(milliseconds: 350));

      expect(tics, const [
        Duration(milliseconds: 100),
        Duration(milliseconds: 200),
        Duration(milliseconds: 300),
      ]);
      expect(chrono.ecoule, const Duration(milliseconds: 350));
      chrono.arreter();
    });
  });

  test('le temps écoulé est mesuré, pas compté en tics (un tic en retard ne décale rien)', () {
    fakeAsync((temps) {
      final chrono = _minuteurSimule().demarrer(const Duration(milliseconds: 100));
      final tics = <Duration>[];
      chrono.tics.listen(tics.add);

      temps.elapse(const Duration(milliseconds: 150));
      expect(chrono.ecoule, const Duration(milliseconds: 150));
      chrono.arreter();
    });
  });

  test('arrêté : plus aucun tic, temps figé, flux fermé', () {
    fakeAsync((temps) {
      final chrono = _minuteurSimule().demarrer(const Duration(milliseconds: 100));
      final tics = <Duration>[];
      var ferme = false;
      chrono.tics.listen(tics.add, onDone: () => ferme = true);
      temps.elapse(const Duration(milliseconds: 250));

      chrono.arreter();
      temps.elapse(const Duration(seconds: 5));

      expect(tics, hasLength(2));
      expect(chrono.ecoule, const Duration(milliseconds: 250));
      expect(ferme, isTrue);
      expect(temps.pendingTimers, isEmpty);
    });
  });

  test('arrêter deux fois : sans effet', () {
    fakeAsync((temps) {
      final chrono = _minuteurSimule().demarrer(const Duration(milliseconds: 100));
      chrono.arreter();
      chrono.arreter();
      expect(temps.pendingTimers, isEmpty);
    });
  });

  test('chronomètre du système par défaut : il avance en temps réel', () async {
    final chrono = const MinuteurSysteme().demarrer(const Duration(milliseconds: 10));
    final premier = await chrono.tics.first;

    expect(premier, greaterThanOrEqualTo(const Duration(milliseconds: 10)));
    expect(chrono.ecoule, greaterThanOrEqualTo(premier));
    chrono.arreter();
  });
}
