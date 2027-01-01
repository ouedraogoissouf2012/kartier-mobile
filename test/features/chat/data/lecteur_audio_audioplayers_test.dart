import 'dart:async';

import 'package:audioplayers_platform_interface/audioplayers_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/chat/data/services/lecteur_audio_audioplayers.dart';
import 'package:kartier_mobile/features/chat/domain/services/lecteur_audio.dart';

/// Plateforme d'audioplayers simulée comme `MediaPlayer` : préparation signalée par un événement
/// (`prepared`), erreur de préparation signalée sur le flux d'événements (et non levée par l'appel),
/// fin de lecture par l'événement `complete`. Le vrai `AudioPlayer` tourne au-dessus.
class _FakePlateforme extends AudioplayersPlatformInterface {
  final Map<String, StreamController<AudioEvent>> _evenements = {};
  final List<String> appels = [];

  /// Durée du fichier ouvert, en millisecondes.
  int? dureeMs = 12340;
  int positionMs = 0;

  /// Fichier que MediaPlayer ne sait pas lire.
  bool fichierIllisible = false;

  String? source;
  bool? sourceLocale;

  late String idLecteur;

  void _emettre(AudioEvent evenement) => _evenements[idLecteur]!.add(evenement);

  /// Fin du fichier atteinte.
  void terminer() => _emettre(const AudioEvent(eventType: AudioEventType.complete));

  @override
  Future<void> create(String playerId) async {
    idLecteur = playerId;
    _evenements[playerId] = StreamController<AudioEvent>.broadcast();
  }

  @override
  Stream<AudioEvent> getEventStream(String playerId) => _evenements[playerId]!.stream;

  @override
  Future<void> setSourceUrl(String playerId, String url, {String? mimeType, bool? isLocal}) async {
    appels.add('source');
    source = url;
    sourceLocale = isLocal;
    if (fichierIllisible) {
      _evenements[playerId]!.addError(PlatformException(code: 'AndroidAudioError', message: 'MEDIA_ERROR_UNKNOWN'));
      return;
    }
    _emettre(AudioEvent(eventType: AudioEventType.duration, duration: Duration(milliseconds: dureeMs ?? 0)));
    _emettre(const AudioEvent(eventType: AudioEventType.prepared, isPrepared: true));
  }

  @override
  Future<int?> getDuration(String playerId) async => dureeMs;

  @override
  Future<int?> getCurrentPosition(String playerId) async => positionMs;

  @override
  Future<void> resume(String playerId) async => appels.add('resume');

  @override
  Future<void> pause(String playerId) async => appels.add('pause');

  @override
  Future<void> stop(String playerId) async => appels.add('stop');

  @override
  Future<void> release(String playerId) async => appels.add('release');

  @override
  Future<void> seek(String playerId, Duration position) async {
    appels.add('seek ${position.inMilliseconds}');
    positionMs = position.inMilliseconds;
    _emettre(const AudioEvent(eventType: AudioEventType.seekComplete));
  }

  @override
  Future<void> dispose(String playerId) async {
    appels.add('dispose');
    await _evenements[playerId]!.close();
  }

  @override
  Future<void> setReleaseMode(String playerId, ReleaseMode releaseMode) async {}

  @override
  Future<void> setVolume(String playerId, double volume) async {}

  @override
  Future<void> setBalance(String playerId, double balance) async {}

  @override
  Future<void> setPlaybackRate(String playerId, double playbackRate) async {}

  @override
  Future<void> setSourceBytes(String playerId, Uint8List bytes, {String? mimeType}) => throw UnimplementedError();

  @override
  Future<void> setAudioContext(String playerId, AudioContext audioContext) async {}

  @override
  Future<void> setPlayerMode(String playerId, PlayerMode playerMode) async {}

  @override
  Future<void> emitLog(String playerId, String message) async {}

  @override
  Future<void> emitError(String playerId, String code, String message) async {}
}

class _FakeGlobale implements GlobalAudioplayersPlatformInterface {
  @override
  Future<void> init() async {}

  @override
  Future<void> setGlobalAudioContext(AudioContext ctx) async {}

  @override
  Future<void> emitGlobalLog(String message) async {}

  @override
  Future<void> emitGlobalError(String code, String message) async {}

  @override
  Stream<GlobalAudioEvent> getGlobalEventStream() => const Stream.empty();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakePlateforme plateforme;
  late LecteurAudioAudioplayers lecteur;
  late List<EtatLecteur> etats;

  setUp(() {
    plateforme = _FakePlateforme();
    AudioplayersPlatformInterface.instance = plateforme;
    GlobalAudioplayersPlatformInterface.instance = _FakeGlobale();
    lecteur = LecteurAudioAudioplayers();
    etats = [];
    lecteur.etats.listen(etats.add);
  });

  tearDown(() async {
    await lecteur.liberer();
  });

  Future<void> vider() => Future<void>.delayed(Duration.zero);

  test('ouvrir : fichier local donné à MediaPlayer, durée rendue', () async {
    final duree = await lecteur.ouvrir('/cache/messages-vocaux/ecoutes/e1');

    expect(duree, const Duration(milliseconds: 12340));
    expect(plateforme.source, '/cache/messages-vocaux/ecoutes/e1');
    expect(plateforme.sourceLocale, isTrue);
  });

  test('ouvrir : durée inconnue de MediaPlayer → null', () async {
    plateforme.dureeMs = null;

    expect(await lecteur.ouvrir('/cache/e1'), isNull);
  });

  test('ouvrir un fichier que MediaPlayer ne sait pas lire : LectureImpossible', () async {
    plateforme.fichierIllisible = true;

    await expectLater(lecteur.ouvrir('/cache/e1'), throwsA(const LectureImpossible()));
  });

  test('lire : lecture lancée, état « en lecture » signalé', () async {
    await lecteur.ouvrir('/cache/e1');

    await lecteur.lire();
    await vider();

    expect(plateforme.appels, ['source', 'resume']);
    expect(etats.last.enLecture, isTrue);
    expect(etats.last.termine, isFalse);
  });

  test('pause : état « en pause » signalé, position relue', () async {
    await lecteur.ouvrir('/cache/e1');
    await lecteur.lire();
    plateforme.positionMs = 3200;

    await lecteur.pause();
    await vider();

    expect(plateforme.appels.last, 'pause');
    expect(etats.last, const EtatLecteur(enLecture: false, position: Duration(milliseconds: 3200), duree: Duration(milliseconds: 12340)));
  });

  test('la position est relue toutes les 200 ms pendant la lecture', () async {
    expect(LecteurAudioAudioplayers.intervallePosition, const Duration(milliseconds: 200));
    await lecteur.ouvrir('/cache/e1');
    await lecteur.lire();

    plateforme.positionMs = 450;
    // Temps réel : la minuterie de 200 ms peut tarder sur un poste chargé ; attente bornée à 5 s.
    for (var i = 0; i < 100 && !etats.any((e) => e.position == const Duration(milliseconds: 450)); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }

    expect(etats.map((e) => e.position), contains(const Duration(milliseconds: 450)));
    expect(etats.last.enLecture, isTrue);
    await lecteur.pause();
  });

  test('chercher : MediaPlayer se place, la position suit', () async {
    await lecteur.ouvrir('/cache/e1');

    await lecteur.chercher(const Duration(seconds: 5));
    await vider();

    expect(plateforme.appels.last, 'seek 5000');
    expect(etats.last.position, const Duration(seconds: 5));
  });

  test('fin du fichier : état « terminé », plus en lecture', () async {
    await lecteur.ouvrir('/cache/e1');
    await lecteur.lire();

    plateforme.terminer();
    await vider();
    await vider();

    expect(etats.last.termine, isTrue);
    expect(etats.last.enLecture, isFalse);
  });

  test('arreter : lecture arrêtée et ressources de MediaPlayer rendues', () async {
    await lecteur.ouvrir('/cache/e1');
    await lecteur.lire();

    await lecteur.arreter();

    expect(plateforme.appels, containsAllInOrder(['stop', 'release']));
  });

  test('nouvelle ouverture : position et fin remises à zéro', () async {
    await lecteur.ouvrir('/cache/e1');
    await lecteur.lire();
    plateforme.terminer();
    await vider();

    plateforme.positionMs = 0;
    await lecteur.ouvrir('/cache/e2');
    await lecteur.lire();
    await vider();

    expect(etats.last.termine, isFalse);
    expect(etats.last.enLecture, isTrue);
    expect(etats.last.position, Duration.zero);
  });
}
