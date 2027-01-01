import 'dart:typed_data';

/// Les fichiers des messages vocaux, dans le cache privé de l'application : enregistrements en attente
/// d'envoi et messages téléchargés pour être écoutés. Aucune autre application n'y accède ; rien n'est
/// écrit dans un espace partagé ni dans la médiathèque de l'appareil.
abstract class FichiersVocaux {
  /// Chemin d'un nouveau fichier d'enregistrement (M4A), propre à cet enregistrement ; son répertoire
  /// existe, le fichier pas encore.
  Future<String> nouvelEnregistrement();

  /// Écrit un message vocal téléchargé dans un nouveau fichier, et rend son chemin.
  Future<String> ecrireEcoute(Uint8List octets);

  /// Taille du fichier en octets, 0 s'il n'existe pas.
  Future<int> taille(String chemin);

  /// Efface le fichier, sans erreur s'il n'existe plus. Lève une [ArgumentError] pour un chemin qui
  /// n'est pas celui d'un fichier vocal : rien d'autre ne peut être effacé par ce biais.
  Future<void> effacer(String chemin);

  /// Efface tous les fichiers vocaux (restes d'une session interrompue). Un fichier demandé pendant la
  /// purge n'est créé qu'après elle.
  Future<void> purger();
}
