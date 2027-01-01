import 'package:equatable/equatable.dart';

/// Ce que le lecteur signale du fichier ouvert.
final class EtatLecteur extends Equatable {
  const EtatLecteur({required this.enLecture, required this.position, this.duree, this.termine = false});

  /// Le son sort (faux en pause, à l'arrêt, une fois la fin atteinte).
  final bool enLecture;

  final Duration position;

  /// Durée du fichier, si le lecteur la connaît.
  final Duration? duree;

  /// La fin du fichier est atteinte.
  final bool termine;

  @override
  List<Object?> get props => [enLecture, position, duree, termine];
}

/// Le fichier ne peut pas être lu (format inconnu du lecteur, contenu abîmé).
final class LectureImpossible implements Exception {
  const LectureImpossible();

  @override
  String toString() => 'LectureImpossible';
}

/// Le lecteur audio de l'appareil : un seul fichier ouvert, donc un seul son à la fois.
abstract class LecteurAudio {
  /// États successifs du fichier ouvert : position, lecture, fin.
  Stream<EtatLecteur> get etats;

  /// Ouvre le fichier local [chemin] (sans le jouer), à la place du précédent. Rend sa durée si le
  /// lecteur la connaît. Lève [LectureImpossible] si le fichier n'est pas lisible.
  Future<Duration?> ouvrir(String chemin);

  /// Joue le fichier ouvert, depuis sa position ; rend la main sans attendre la fin.
  Future<void> lire();

  Future<void> pause();

  Future<void> chercher(Duration position);

  /// Arrête la lecture et ferme le fichier.
  Future<void> arreter();

  /// Rend les ressources du lecteur : il n'est plus utilisable.
  Future<void> liberer();
}
