import 'package:equatable/equatable.dart';

/// Pourquoi un écran affiche la copie locale plutôt que la réponse du serveur.
enum CauseIndisponibilite {
  /// Le serveur est injoignable : pas de réseau, ou réseau qui n'aboutit pas.
  horsLigne,

  /// Le serveur a répondu par une erreur (5xx) ou une réponse inexploitable.
  serveurIndisponible,
}

/// D'où viennent les données affichées par un écran (#15).
sealed class Provenance extends Equatable {
  const Provenance();
}

/// Données lues sur le serveur à l'instant : à jour.
final class DuServeur extends Provenance {
  const DuServeur();

  @override
  List<Object?> get props => const [];
}

/// Serveur indisponible : données enregistrées sur l'appareil lors de la dernière lecture réussie,
/// le [enregistreLe] (instant UTC, horloge de l'appareil). L'écran le signale à l'utilisateur.
final class DuCache extends Provenance {
  const DuCache({required this.enregistreLe, required this.cause});

  final DateTime enregistreLe;
  final CauseIndisponibilite cause;

  @override
  List<Object?> get props => [enregistreLe, cause];
}

/// Le résultat d'une lecture : les [donnees] et leur [provenance].
class Lecture<T> {
  const Lecture(this.donnees, [this.provenance = const DuServeur()]);

  final T donnees;
  final Provenance provenance;

  bool get depuisLeCache => provenance is DuCache;
}

/// Provenance d'un écran qui assemble plusieurs lectures (profil et statistiques…) : s'il en est
/// une qui vient de la copie locale, l'écran est hors ligne, et la date affichée est la plus
/// ancienne, celle de la donnée la moins fraîche.
Provenance provenanceCombinee(Iterable<Provenance> provenances) {
  DuCache? plusAncienne;
  for (final provenance in provenances) {
    if (provenance is DuCache &&
        (plusAncienne == null || provenance.enregistreLe.isBefore(plusAncienne.enregistreLe))) {
      plusAncienne = provenance;
    }
  }
  return plusAncienne ?? const DuServeur();
}
