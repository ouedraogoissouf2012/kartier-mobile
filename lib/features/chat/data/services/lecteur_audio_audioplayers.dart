import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

import '../../domain/services/lecteur_audio.dart';

/// Lecture par le greffon `audioplayers` : `MediaPlayer` d'Android, sur un fichier local du cache privé
/// (le message est téléchargé avec le jeton par le client de l'API, jamais lu par URL : le jeton ne
/// quitte pas l'application et le serveur interdit toute mise en cache hors d'elle).
///
/// Limite connue : quand le système retire durablement le son à l'application (une autre application
/// joue), `MediaPlayer` se met en pause sans que l'état n'en soit signalé ; le bouton montre alors
/// « pause » jusqu'au prochain appui. Une interruption passagère (appel) reprend d'elle-même.
class LecteurAudioAudioplayers implements LecteurAudio {
  LecteurAudioAudioplayers({AudioPlayer? lecteur}) : _lecteur = lecteur ?? AudioPlayer() {
    // Position relue à intervalle fixe (et non à chaque image) : 5 fois par seconde suffisent à une barre
    // de progression, sans réveiller l'écran 60 fois par seconde.
    _lecteur.positionUpdater = TimerPositionUpdater(getPosition: _lecteur.getCurrentPosition, interval: intervallePosition);
    _abonnements = [
      _lecteur.onPlayerStateChanged.listen(_suivreEtat, onError: _ignorer),
      _lecteur.onPositionChanged.listen((position) {
        _position = position;
        _signaler();
      }, onError: _ignorer),
      _lecteur.onDurationChanged.listen((duree) {
        _duree = duree;
        _signaler();
      }, onError: _ignorer),
    ];
  }

  static const intervallePosition = Duration(milliseconds: 200);

  final AudioPlayer _lecteur;
  late final List<StreamSubscription<Object?>> _abonnements;
  final _etats = StreamController<EtatLecteur>.broadcast();

  var _enLecture = false;
  var _termine = false;
  var _position = Duration.zero;
  Duration? _duree;

  @override
  Stream<EtatLecteur> get etats => _etats.stream;

  @override
  Future<Duration?> ouvrir(String chemin) async {
    _enLecture = false;
    _termine = false;
    _position = Duration.zero;
    _duree = null;
    try {
      await _lecteur.setSource(DeviceFileSource(chemin));
      return _duree = await _lecteur.getDuration();
    } on Exception {
      // Erreur de MediaPlayer (format inconnu, fichier abîmé) ou préparation qui n'aboutit pas.
      throw const LectureImpossible();
    }
  }

  @override
  Future<void> lire() => _lecteur.resume();

  @override
  Future<void> pause() => _lecteur.pause();

  @override
  Future<void> chercher(Duration position) => _lecteur.seek(position);

  @override
  Future<void> arreter() => _lecteur.release();

  @override
  Future<void> liberer() async {
    for (final abonnement in _abonnements) {
      await abonnement.cancel();
    }
    await _etats.close();
    await _lecteur.dispose();
  }

  void _suivreEtat(PlayerState etat) {
    _enLecture = etat == PlayerState.playing;
    _termine = etat == PlayerState.completed;
    _signaler();
  }

  void _signaler() {
    if (_etats.isClosed) return;
    _etats.add(EtatLecteur(enLecture: _enLecture, position: _position, duree: _duree, termine: _termine));
  }

  /// Les erreurs du lecteur sont déjà rendues par l'opération qui les provoque (ouverture).
  static void _ignorer(Object _) {}
}
