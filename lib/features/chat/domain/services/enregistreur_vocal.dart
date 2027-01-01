import 'package:equatable/equatable.dart';

/// Le fichier d'un enregistrement terminé.
final class FichierEnregistre extends Equatable {
  const FichierEnregistre({required this.chemin, required this.taille});

  final String chemin;

  /// Taille en octets ; 0 si rien n'a été écrit.
  final int taille;

  @override
  List<Object?> get props => [chemin, taille];
}

/// Le micro de l'appareil, qui enregistre un message vocal dans un fichier du cache privé de
/// l'application (M4A, AAC). Un seul enregistrement à la fois.
abstract class EnregistreurVocal {
  /// Vrai si l'application peut utiliser le micro. Si l'autorisation n'a pas encore été accordée, le
  /// système la demande à l'utilisateur (fenêtre du système) ; faux s'il la refuse, ou l'a refusée
  /// définitivement.
  Future<bool> autoriser();

  /// Commence un enregistrement dans un nouveau fichier. Lève `MicroIndisponible` si le micro ne peut
  /// pas être ouvert ; aucun fichier ne reste alors.
  Future<void> demarrer();

  /// Niveau sonore capté à l'instant, de 0 (silence) à 1.
  Future<double> niveau();

  /// Termine l'enregistrement en cours et rend son fichier, ou `null` si aucun n'était en cours ou si
  /// rien n'a pu être écrit (le fichier éventuel est alors effacé).
  Future<FichierEnregistre?> arreter();

  /// Interrompt l'enregistrement en cours, s'il y en a un, et efface son fichier.
  Future<void> annuler();

  /// Efface le fichier d'un enregistrement terminé (envoyé ou abandonné).
  Future<void> effacer(String chemin);

  /// Interrompt l'enregistrement en cours (fichier effacé) et rend le micro : l'enregistreur n'est plus
  /// utilisable.
  Future<void> liberer();
}
