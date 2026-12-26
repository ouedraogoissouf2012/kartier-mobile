import 'dart:async';
import 'dart:typed_data';

import 'package:kartier_mobile/features/chat/domain/entities/audio_vocal.dart';
import 'package:kartier_mobile/features/chat/domain/entities/echec_enregistrement.dart';
import 'package:kartier_mobile/features/chat/domain/entities/enregistrement_vocal.dart';
import 'package:kartier_mobile/features/chat/domain/entities/message.dart';
import 'package:kartier_mobile/features/chat/domain/repositories/message_vocal_repository.dart';
import 'package:kartier_mobile/features/chat/domain/services/enregistreur_vocal.dart';
import 'package:kartier_mobile/features/chat/domain/services/fichiers_vocaux.dart';
import 'package:kartier_mobile/features/chat/domain/services/lecteur_audio.dart';
import 'package:kartier_mobile/features/chat/domain/services/minuteur.dart';

/// Un message vocal tel que le domaine le voit après décodage d'une réponse du serveur.
ChatMessage messageVocalDeTest(
  String id, {
  String conversationId = 'conv-1',
  String auteurId = 'u-presta-1',
  Duration duree = const Duration(milliseconds: 12340),
}) =>
    ChatMessage(
      id: id,
      conversationId: conversationId,
      auteurId: auteurId,
      auteurNom: 'Awa Koné',
      contenu: 'Message vocal (0:12)',
      lu: false,
      createdAt: DateTime(2026, 12, 25, 10),
      audio: AudioVocal(duree: duree, typeMime: 'audio/mp4', chemin: '/api/v1/messages/audio/$id'),
    );

/// Substitut du micro : chaque enregistrement « écrit » un fichier fictif de [tailleProduite] octets.
/// Les autorisations, démarrages et arrêts peuvent être retenus ou échouer ; les appels sont relevés.
class FakeEnregistreurVocal implements EnregistreurVocal {
  bool autorisation = true;
  Object? erreurAutorisation;
  Completer<void>? autorisationRetenue;

  Object? erreurDemarrage;
  Completer<void>? demarrageRetenu;

  /// Taille du fichier rendu à l'arrêt ; `null` : rien n'a été écrit (l'arrêt rend `null`).
  int? tailleProduite = 96000;
  Completer<void>? arretRetenu;

  /// Niveaux rendus successivement (le dernier se répète) ; [erreurNiveau] fait échouer la lecture.
  List<double> niveaux = const [0.5];
  Object? erreurNiveau;
  var _niveauxRendus = 0;

  int autorisations = 0;
  int demarrages = 0;
  int arrets = 0;
  int annulations = 0;
  int liberations = 0;
  final List<String> effaces = [];

  String? _enCours;

  /// Chemin du fichier de l'enregistrement en cours (ou du dernier démarré).
  String? dernierChemin;

  bool get enregistre => _enCours != null;

  @override
  Future<bool> autoriser() async {
    autorisations++;
    await autorisationRetenue?.future;
    final erreur = erreurAutorisation;
    if (erreur != null) throw erreur;
    return autorisation;
  }

  @override
  Future<void> demarrer() async {
    demarrages++;
    await demarrageRetenu?.future;
    final erreur = erreurDemarrage;
    if (erreur != null) throw erreur;
    _enCours = dernierChemin = '/cache/messages-vocaux/enregistrements/enr-$demarrages.m4a';
  }

  @override
  Future<double> niveau() async {
    final erreur = erreurNiveau;
    if (erreur != null) throw erreur;
    final indice = _niveauxRendus < niveaux.length ? _niveauxRendus : niveaux.length - 1;
    _niveauxRendus++;
    return niveaux[indice];
  }

  @override
  Future<FichierEnregistre?> arreter() async {
    arrets++;
    await arretRetenu?.future;
    final chemin = _enCours;
    _enCours = null;
    final taille = tailleProduite;
    if (chemin == null || taille == null) return null;
    return FichierEnregistre(chemin: chemin, taille: taille);
  }

  @override
  Future<void> annuler() async {
    annulations++;
    final chemin = _enCours;
    _enCours = null;
    if (chemin != null) effaces.add(chemin);
  }

  @override
  Future<void> effacer(String chemin) async => effaces.add(chemin);

  @override
  Future<void> liberer() async {
    liberations++;
    await annuler();
  }
}

/// Chronomètre piloté par le test : [ecoule] est fixé à la main, [tic] signale un intervalle. Les tics
/// sont livrés de façon asynchrone, comme ceux du minuteur du système (une minuterie).
class FakeChronometre implements Chronometre {
  FakeChronometre(this.intervalle);

  final Duration intervalle;
  final _tics = StreamController<Duration>.broadcast();

  @override
  Duration ecoule = Duration.zero;

  bool arrete = false;

  /// Fait avancer le temps jusqu'à [instant] et le signale, comme le ferait le minuteur du système.
  void tic(Duration instant) {
    ecoule = instant;
    if (!arrete) _tics.add(instant);
  }

  @override
  Stream<Duration> get tics => _tics.stream;

  @override
  void arreter() {
    if (arrete) return;
    arrete = true;
    _tics.close();
  }
}

class FakeMinuteur implements Minuteur {
  final List<FakeChronometre> chronometres = [];

  FakeChronometre get dernier => chronometres.last;

  @override
  Chronometre demarrer(Duration intervalle) {
    final chrono = FakeChronometre(intervalle);
    chronometres.add(chrono);
    return chrono;
  }
}

/// Substitut du serveur des messages vocaux : un envoi rend un message vocal de [idProchainMessage]
/// (auteur : le client connecté), une écoute rend [octets]. Erreurs et retenues programmables.
class FakeMessageVocalRepository implements MessageVocalRepository {
  String idProchainMessage = 'm-vocal';
  List<double> progressionSimulee = const [0.5, 1.0];
  Object? erreurEnvoi;
  Completer<void>? envoiRetenu;
  void Function(double part)? derniereProgression;
  final List<({String conversationId, EnregistrementVocal enregistrement})> envois = [];

  Uint8List octets = Uint8List.fromList([0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70]);
  Object? erreurLecture;
  final Map<String, Completer<void>> lecturesRetenues = {};
  final List<AudioVocal> lectures = [];

  @override
  Future<ChatMessage> envoyer({
    required String conversationId,
    required EnregistrementVocal enregistrement,
    void Function(double part)? progression,
  }) async {
    envois.add((conversationId: conversationId, enregistrement: enregistrement));
    derniereProgression = progression;
    for (final part in progressionSimulee) {
      progression?.call(part);
    }
    await envoiRetenu?.future;
    final erreur = erreurEnvoi;
    if (erreur != null) throw erreur;
    return messageVocalDeTest(
      idProchainMessage,
      conversationId: conversationId,
      auteurId: 'u-client-1',
      duree: enregistrement.duree,
    );
  }

  @override
  Future<Uint8List> lire(AudioVocal audio) async {
    lectures.add(audio);
    await lecturesRetenues[audio.chemin]?.future;
    final erreur = erreurLecture;
    if (erreur != null) throw erreur;
    return octets;
  }
}

/// Cache des fichiers vocaux en mémoire.
class FakeFichiersVocaux implements FichiersVocaux {
  final Map<String, Uint8List> ecoutes = {};
  final List<String> effaces = [];
  int purges = 0;
  var _numero = 0;

  @override
  Future<String> nouvelEnregistrement() async => '/cache/messages-vocaux/enregistrements/n${++_numero}.m4a';

  @override
  Future<String> ecrireEcoute(Uint8List octets) async {
    final chemin = '/cache/messages-vocaux/ecoutes/e${++_numero}';
    ecoutes[chemin] = octets;
    return chemin;
  }

  @override
  Future<int> taille(String chemin) async => ecoutes[chemin]?.length ?? 0;

  @override
  Future<void> effacer(String chemin) async {
    effaces.add(chemin);
    ecoutes.remove(chemin);
  }

  @override
  Future<void> purger() async {
    purges++;
    ecoutes.clear();
  }
}

/// Lecteur piloté par le test : [emettre] simule les états que le vrai lecteur signale (position,
/// fin, pause imposée par le système). Les commandes sont relevées dans l'ordre.
class FakeLecteurAudio implements LecteurAudio {
  final _etats = StreamController<EtatLecteur>.broadcast();
  final List<String> commandes = [];

  /// Durée rendue par [ouvrir] ; `null` : le lecteur ne la connaît pas.
  Duration? dureeOuverte = const Duration(milliseconds: 12340);
  Object? erreurOuverture;

  /// Retient toutes les ouvertures.
  Completer<void>? ouvertureRetenue;

  /// Retient l'ouverture d'un fichier précis seulement (les autres répondent aussitôt).
  final Map<String, Completer<void>> ouverturesRetenues = {};

  String? fichierOuvert;
  bool libere = false;

  void emettre(EtatLecteur etat) => _etats.add(etat);

  @override
  Stream<EtatLecteur> get etats => _etats.stream;

  @override
  Future<Duration?> ouvrir(String chemin) async {
    commandes.add('ouvrir $chemin');
    await ouvertureRetenue?.future;
    await ouverturesRetenues[chemin]?.future;
    final erreur = erreurOuverture;
    if (erreur != null) throw erreur;
    fichierOuvert = chemin;
    return dureeOuverte;
  }

  @override
  Future<void> lire() async => commandes.add('lire');

  @override
  Future<void> pause() async => commandes.add('pause');

  @override
  Future<void> chercher(Duration position) async => commandes.add('chercher ${position.inMilliseconds}');

  @override
  Future<void> arreter() async {
    commandes.add('arreter');
    fichierOuvert = null;
  }

  @override
  Future<void> liberer() async {
    commandes.add('liberer');
    libere = true;
    await _etats.close();
  }
}

/// Un échec d'enregistrement levé par le micro du substitut.
const microIndisponible = MicroIndisponible();
