import 'package:flutter/services.dart';
import 'package:record/record.dart';

import '../../domain/entities/echec_enregistrement.dart';
import '../../domain/services/enregistreur_vocal.dart';
import '../../domain/services/fichiers_vocaux.dart';

/// Enregistrement par le greffon `record` : sur Android, `AudioRecord` + encodeur AAC de `MediaCodec`,
/// écrits par `MediaMuxer` dans un conteneur MPEG-4 non fragmenté (M4A) à une seule piste AAC — l'un des
/// formats que le serveur accepte (kartier-backend #12), sans conversion.
///
/// Permission : `RECORD_AUDIO`, déclarée par le greffon et demandée au moment de l'enregistrement.
class EnregistreurVocalRecord implements EnregistreurVocal {
  EnregistreurVocalRecord(this._fichiers, {AudioRecorder? enregistreur})
      : _enregistreur = enregistreur ?? AudioRecorder();

  final FichiersVocaux _fichiers;
  final AudioRecorder _enregistreur;

  /// Voix : AAC-LC mono à 44,1 kHz et 64 kbit/s, soit environ 480 Ko pour 60 s (2 Mo admis). La
  /// gestion du Bluetooth SCO est laissée au système : le greffon la démarrerait lui-même, ce qui
  /// change le routage audio de tout l'appareil.
  static const configuration = RecordConfig(
    encoder: AudioEncoder.aacLc,
    bitRate: 64000,
    sampleRate: 44100,
    numChannels: 1,
    androidConfig: AndroidRecordConfig(manageBluetooth: false),
  );

  /// En deçà, silence ; à 0 dBFS, niveau maximal.
  static const plancherDecibels = -50.0;

  /// Fichier de l'enregistrement en cours, connu dès le démarrage demandé : une annulation pendant le
  /// démarrage efface aussi ce fichier.
  String? _enCours;
  bool _libere = false;

  @override
  Future<bool> autoriser() => _enregistreur.hasPermission();

  @override
  Future<void> demarrer() async {
    if (_libere) throw StateError('enregistreur libéré');
    final chemin = await _fichiers.nouvelEnregistrement();
    _enCours = chemin;
    try {
      await _enregistreur.start(configuration, path: chemin);
    } on PlatformException {
      _enCours = null;
      await _fichiers.effacer(chemin);
      throw const MicroIndisponible();
    }
  }

  @override
  Future<double> niveau() async => niveauDepuisDecibels((await _enregistreur.getAmplitude()).current);

  /// Niveau affiché pour une amplitude en dBFS (de -160 à 0) : linéaire de [plancherDecibels] à 0.
  static double niveauDepuisDecibels(double decibels) {
    if (decibels.isNaN) return 0;
    return ((decibels - plancherDecibels) / -plancherDecibels).clamp(0.0, 1.0);
  }

  @override
  Future<FichierEnregistre?> arreter() async {
    final chemin = _enCours;
    if (chemin == null) return null;
    _enCours = null;
    try {
      await _enregistreur.stop();
    } on PlatformException {
      // Le conteneur n'a pas pu être finalisé (arrêt aussitôt après le démarrage, avant le premier
      // échantillon) : le fichier n'est pas lisible.
      await _fichiers.effacer(chemin);
      return null;
    }
    final taille = await _fichiers.taille(chemin);
    if (taille <= 0) {
      await _fichiers.effacer(chemin);
      return null;
    }
    return FichierEnregistre(chemin: chemin, taille: taille);
  }

  @override
  Future<void> annuler() async {
    final chemin = _enCours;
    if (chemin == null) return;
    _enCours = null;
    try {
      await _enregistreur.cancel();
    } finally {
      await _fichiers.effacer(chemin);
    }
  }

  @override
  Future<void> effacer(String chemin) => _fichiers.effacer(chemin);

  @override
  Future<void> liberer() async {
    if (_libere) return;
    _libere = true;
    try {
      await annuler();
    } finally {
      await _enregistreur.dispose();
    }
  }
}
