import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../../domain/services/fichiers_vocaux.dart';

/// Fichiers vocaux dans `<cache de l'application>/messages-vocaux/` (Android : `Context.getCacheDir()`,
/// privé à l'application ; le système peut le vider s'il manque de place) :
/// - `enregistrements/` : messages enregistrés, effacés après l'envoi ou l'abandon ;
/// - `ecoutes/` : messages téléchargés pour être écoutés, effacés à la fermeture de la conversation.
/// Le serveur interdit toute mise en cache (`Cache-Control: no-store`) hors de l'application : ces
/// copies n'en sortent pas. La purge au démarrage efface les restes d'une session interrompue.
///
/// Les noms de fichiers sont tirés au hasard par l'application, jamais repris du serveur.
class FichiersVocauxCache implements FichiersVocaux {
  FichiersVocauxCache({Future<Directory> Function()? racine}) : _racine = racine ?? getTemporaryDirectory;

  final Future<Directory> Function() _racine;
  final Random _hasard = Random.secure();

  /// Dernière purge demandée (terminée ou non, sans erreur) : toute création de fichier l'attend.
  Future<void>? _purge;

  static const _dossier = 'messages-vocaux';

  @override
  Future<String> nouvelEnregistrement() async =>
      '${(await _sousDossier('enregistrements')).path}${Platform.pathSeparator}${_nom()}.m4a';

  @override
  Future<String> ecrireEcoute(Uint8List octets) async {
    final fichier = File('${(await _sousDossier('ecoutes')).path}${Platform.pathSeparator}${_nom()}');
    await fichier.writeAsBytes(octets, flush: true);
    return fichier.path;
  }

  @override
  Future<int> taille(String chemin) async {
    final fichier = File(chemin);
    if (!await fichier.exists()) return 0;
    return fichier.length();
  }

  @override
  Future<void> effacer(String chemin) async {
    if (!_estFichierVocal(chemin, await _repertoire())) {
      throw ArgumentError.value(chemin, 'chemin', 'pas un fichier vocal de l’application');
    }
    try {
      await File(chemin).delete();
    } on PathNotFoundException {
      // Déjà effacé : il n'y a plus rien à faire.
    }
  }

  @override
  Future<void> purger() {
    Future<void> effacerTout() async {
      final repertoire = await _repertoire();
      if (await repertoire.exists()) await repertoire.delete(recursive: true);
    }

    final precedente = _purge;
    final purge = precedente == null ? effacerTout() : precedente.then((_) => effacerTout());
    // Une purge qui échoue (fichier verrouillé…) est rapportée à qui l'a demandée, mais n'empêche pas
    // les enregistrements suivants.
    _purge = purge.then<void>((_) {}, onError: (Object _) {});
    return purge;
  }

  Future<Directory> _repertoire() async => Directory('${(await _racine()).path}${Platform.pathSeparator}$_dossier');

  Future<Directory> _sousDossier(String nom) async {
    final purge = _purge;
    if (purge != null) await purge;
    return Directory('${(await _repertoire()).path}${Platform.pathSeparator}$nom').create(recursive: true);
  }

  /// Horodatage et 64 bits aléatoires : unique sans dépendre d'un compteur partagé.
  String _nom() {
    final hasard = List.generate(4, (_) => _hasard.nextInt(1 << 16).toRadixString(16).padLeft(4, '0')).join();
    return '${DateTime.now().microsecondsSinceEpoch}-$hasard';
  }

  /// Vrai si [chemin], une fois `.` et `..` résolus, désigne un fichier sous [repertoire].
  static bool _estFichierVocal(String chemin, Directory repertoire) {
    final cible = Uri.file(chemin).normalizePath().path;
    final base = Uri.directory(repertoire.path).normalizePath().path;
    return cible.startsWith(base) && cible.length > base.length;
  }
}
