import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/chat/data/services/enregistreur_vocal_record.dart';
import 'package:kartier_mobile/features/chat/data/services/fichiers_vocaux_cache.dart';
import 'package:kartier_mobile/features/chat/domain/entities/echec_enregistrement.dart';
import 'package:kartier_mobile/features/chat/domain/services/enregistreur_vocal.dart';
import 'package:record/record.dart';

/// Plateforme du greffon `record` simulée : le vrai `AudioRecorder` (sémaphore, flux d'état) tourne
/// au-dessus. Un enregistrement « écrit » [octetsEcrits] dans le fichier demandé à l'arrêt, comme
/// `MediaMuxer` ; l'annulation l'efface, comme le greffon Android.
class _FakeRecordPlatform extends RecordPlatform {
  bool permission = true;
  PlatformException? erreurDemarrage;
  PlatformException? erreurArret;
  PlatformException? erreurAnnulation;
  List<int> octetsEcrits = List.filled(4096, 7);
  double amplitude = -25;

  final List<String> appels = [];
  RecordConfig? configuration;
  String? chemin;
  bool? demandeAutorisation;
  final _etats = StreamController<RecordState>.broadcast();

  @override
  Future<void> create(String recorderId) async => appels.add('create');

  @override
  Future<bool> hasPermission(String recorderId, {bool request = true}) async {
    appels.add('hasPermission');
    demandeAutorisation = request;
    return permission;
  }

  @override
  Future<void> start(String recorderId, RecordConfig config, {required String path}) async {
    appels.add('start');
    final erreur = erreurDemarrage;
    if (erreur != null) {
      // Le greffon a pu créer le fichier avant d'échouer à ouvrir le micro.
      File(path).writeAsBytesSync(const [0]);
      throw erreur;
    }
    configuration = config;
    chemin = path;
    _etats.add(RecordState.record);
  }

  @override
  Future<String?> stop(String recorderId) async {
    appels.add('stop');
    final erreur = erreurArret;
    if (erreur != null) throw erreur;
    final cible = chemin;
    if (cible != null && octetsEcrits.isNotEmpty) File(cible).writeAsBytesSync(octetsEcrits);
    _etats.add(RecordState.stop);
    return cible;
  }

  @override
  Future<void> cancel(String recorderId) async {
    appels.add('cancel');
    final erreur = erreurAnnulation;
    if (erreur != null) throw erreur;
    final cible = chemin;
    if (cible != null && File(cible).existsSync()) File(cible).deleteSync();
    _etats.add(RecordState.stop);
  }

  @override
  Future<Amplitude> getAmplitude(String recorderId) async => Amplitude(current: amplitude, max: 0);

  @override
  Future<void> dispose(String recorderId) async => appels.add('dispose');

  @override
  Stream<RecordState> onStateChanged(String recorderId) => _etats.stream;

  @override
  Future<bool> isRecording(String recorderId) async => chemin != null;

  @override
  Future<bool> isPaused(String recorderId) async => false;

  @override
  Future<void> pause(String recorderId) async {}

  @override
  Future<void> resume(String recorderId) async {}

  @override
  Future<bool> isEncoderSupported(String recorderId, AudioEncoder encoder) async => true;

  @override
  Future<List<InputDevice>> listInputDevices(String recorderId) async => const [];

  @override
  Future<Stream<Uint8List>> startStream(String recorderId, RecordConfig config) => throw UnimplementedError();
}

void main() {
  late Directory cache;
  late _FakeRecordPlatform plateforme;
  late EnregistreurVocalRecord enregistreur;

  setUp(() {
    cache = Directory.systemTemp.createTempSync('kartier-record-');
    plateforme = _FakeRecordPlatform();
    RecordPlatform.instance = plateforme;
    enregistreur = EnregistreurVocalRecord(FichiersVocauxCache(racine: () async => cache));
  });

  tearDown(() => cache.deleteSync(recursive: true));

  List<FileSystemEntity> fichiersVocaux() {
    final dossier = Directory('${cache.path}/messages-vocaux/enregistrements');
    return dossier.existsSync() ? dossier.listSync() : const [];
  }

  group('autoriser', () {
    test('demande la permission du micro au système si besoin', () async {
      expect(await enregistreur.autoriser(), isTrue);
      expect(plateforme.demandeAutorisation, isTrue);
    });

    test('refus : faux', () async {
      plateforme.permission = false;

      expect(await enregistreur.autoriser(), isFalse);
    });
  });

  group('demarrer', () {
    test('AAC-LC mono, 44,1 kHz, 64 kbit/s, Bluetooth laissé au système, dans le cache des enregistrements',
        () async {
      await enregistreur.demarrer();

      final config = plateforme.configuration!;
      expect(config.encoder, AudioEncoder.aacLc);
      expect(config.numChannels, 1);
      expect(config.sampleRate, 44100);
      expect(config.bitRate, 64000);
      expect(config.androidConfig.manageBluetooth, isFalse);
      expect(File(plateforme.chemin!).parent.path, endsWith('messages-vocaux${Platform.pathSeparator}enregistrements'));
      expect(plateforme.chemin, endsWith('.m4a'));
    });

    test('micro refusé par le système : MicroIndisponible, aucun fichier ne reste', () async {
      plateforme.erreurDemarrage = PlatformException(code: 'record', message: 'micro occupé');

      await expectLater(enregistreur.demarrer(), throwsA(const MicroIndisponible()));
      expect(fichiersVocaux(), isEmpty);
      expect(await enregistreur.arreter(), isNull);
      expect(plateforme.appels, isNot(contains('stop')), reason: 'aucun enregistrement n’est en cours');
    });

    test('après libération : refusé', () async {
      await enregistreur.liberer();

      await expectLater(enregistreur.demarrer(), throwsStateError);
    });
  });

  group('niveau', () {
    test('amplitude en dBFS ramenée de 0 à 1', () async {
      plateforme.amplitude = -25;
      expect(await enregistreur.niveau(), 0.5);
    });

    for (final (decibels, niveau) in [
      (-160.0, 0.0),
      (-50.0, 0.0),
      (-50.5, 0.0),
      (-37.5, 0.25),
      (0.0, 1.0),
      (3.0, 1.0),
      (double.nan, 0.0),
      (double.negativeInfinity, 0.0),
    ]) {
      test('$decibels dBFS → $niveau', () {
        expect(EnregistreurVocalRecord.niveauDepuisDecibels(decibels), niveau);
      });
    }
  });

  group('arreter', () {
    test('rend le fichier écrit et sa taille', () async {
      await enregistreur.demarrer();

      final fichier = await enregistreur.arreter();

      expect(fichier, FichierEnregistre(chemin: plateforme.chemin!, taille: 4096));
      expect(File(fichier!.chemin).readAsBytesSync(), hasLength(4096));
    });

    test('aucun enregistrement en cours : null, sans appel au greffon', () async {
      expect(await enregistreur.arreter(), isNull);
      expect(plateforme.appels, isNot(contains('stop')));
    });

    test('conteneur non finalisé (arrêt avant le premier échantillon) : null, fichier effacé', () async {
      await enregistreur.demarrer();
      File(plateforme.chemin!).writeAsBytesSync([1, 2, 3]);
      plateforme.erreurArret = PlatformException(code: 'record', message: 'Failed to stop the muxer');

      expect(await enregistreur.arreter(), isNull);
      expect(fichiersVocaux(), isEmpty);
    });

    test('rien d’écrit : null', () async {
      plateforme.octetsEcrits = const [];
      await enregistreur.demarrer();

      expect(await enregistreur.arreter(), isNull);
    });

    test('second arrêt : null', () async {
      await enregistreur.demarrer();
      await enregistreur.arreter();

      expect(await enregistreur.arreter(), isNull);
    });
  });

  group('annuler et effacer', () {
    test('annuler : enregistrement interrompu, fichier effacé', () async {
      await enregistreur.demarrer();
      File(plateforme.chemin!).writeAsBytesSync([1, 2, 3]);

      await enregistreur.annuler();

      expect(plateforme.appels, contains('cancel'));
      expect(fichiersVocaux(), isEmpty);
      expect(await enregistreur.arreter(), isNull);
    });

    test('annulation refusée par le greffon : le fichier est effacé quand même, l’erreur remonte', () async {
      await enregistreur.demarrer();
      File(plateforme.chemin!).writeAsBytesSync([1, 2, 3]);
      plateforme.erreurAnnulation = PlatformException(code: 'record', message: 'cancel');

      await expectLater(enregistreur.annuler(), throwsA(isA<PlatformException>()));
      expect(fichiersVocaux(), isEmpty);
    });

    test('annuler sans enregistrement : sans appel au greffon', () async {
      await enregistreur.annuler();
      expect(plateforme.appels, isNot(contains('cancel')));
    });

    test('effacer un enregistrement terminé', () async {
      await enregistreur.demarrer();
      final fichier = await enregistreur.arreter();

      await enregistreur.effacer(fichier!.chemin);

      expect(fichiersVocaux(), isEmpty);
    });
  });

  group('liberer', () {
    test('pendant un enregistrement : interrompu, fichier effacé, greffon libéré', () async {
      await enregistreur.demarrer();

      await enregistreur.liberer();

      expect(plateforme.appels, containsAllInOrder(['cancel', 'dispose']));
      expect(fichiersVocaux(), isEmpty);
    });

    test('deux fois : une seule libération', () async {
      await enregistreur.autoriser();
      await enregistreur.liberer();
      await enregistreur.liberer();

      expect(plateforme.appels.where((a) => a == 'dispose'), hasLength(1));
    });
  });
}
