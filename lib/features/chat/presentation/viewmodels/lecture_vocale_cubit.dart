import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../domain/entities/audio_vocal.dart';
import '../../domain/entities/message.dart';
import '../../domain/repositories/message_vocal_repository.dart';
import '../../domain/services/fichiers_vocaux.dart';
import '../../domain/services/lecteur_audio.dart';

// ── Pistes ─────────────────────────────────────────────────────────────────────────────────────

/// Ce que l'on peut écouter : un message vocal de la conversation, ou l'enregistrement que
/// l'utilisateur s'apprête à envoyer.
sealed class SourceVocale extends Equatable {
  const SourceVocale();

  /// Désigne la piste dans l'état de lecture.
  String get cle;

  /// Durée affichée tant que le lecteur ne donne pas la sienne.
  Duration get dureeAnnoncee;
}

/// Un message vocal, téléchargé à la première écoute.
final class SourceMessage extends SourceVocale {
  const SourceMessage(this.messageId, this.audio);

  /// Lève une [ArgumentError] si [message] n'est pas un message vocal.
  factory SourceMessage.depuis(ChatMessage message) {
    final audio = message.audio;
    if (audio == null) throw ArgumentError.value(message.id, 'message', 'pas un message vocal');
    return SourceMessage(message.id, audio);
  }

  final String messageId;
  final AudioVocal audio;

  @override
  String get cle => 'message:$messageId';

  @override
  Duration get dureeAnnoncee => audio.duree;

  @override
  List<Object?> get props => [messageId, audio];
}

/// Un fichier déjà sur l'appareil (aperçu d'un enregistrement), lu sans téléchargement. Son fichier
/// appartient à qui l'a créé : la lecture ne l'efface jamais.
final class SourceFichier extends SourceVocale {
  const SourceFichier(this.chemin, this.duree);

  final String chemin;
  final Duration duree;

  @override
  String get cle => 'fichier:$chemin';

  @override
  Duration get dureeAnnoncee => duree;

  @override
  List<Object?> get props => [chemin, duree];
}

// ── État ───────────────────────────────────────────────────────────────────────────────────────

enum PhaseLecture { arretee, chargement, lecture, pause }

/// Pourquoi une piste n'a pas pu être écoutée.
enum EchecLecture {
  /// Serveur injoignable : réessayer une fois connecté.
  horsLigne,

  /// Message inaccessible ou introuvable (403, 404) : réessayer n'y changera rien.
  indisponible,

  /// Jeton expiré (401) : seule une reconnexion y remédie.
  sessionExpiree,

  /// Fichier que le lecteur de l'appareil ne sait pas lire.
  illisible,

  /// Toute autre erreur : une nouvelle tentative peut réussir.
  inconnue;

  bool get peutReessayer => this == horsLigne || this == inconnue;
}

/// La piste active (une seule à la fois) et où en est sa lecture. Les autres pistes sont arrêtées.
final class EtatLectureVocale extends Equatable {
  const EtatLectureVocale({this.cle, this.phase = PhaseLecture.arretee, this.position = Duration.zero, this.duree, this.echec});

  /// Clé de la piste active ([SourceVocale.cle]), `null` si rien n'est actif.
  final String? cle;
  final PhaseLecture phase;
  final Duration position;

  /// Durée de la piste active : celle du lecteur, à défaut celle annoncée.
  final Duration? duree;

  /// La dernière tentative d'écoute de la piste active a échoué.
  final EchecLecture? echec;

  PhaseLecture phaseDe(String cle) => this.cle == cle ? phase : PhaseLecture.arretee;

  Duration positionDe(String cle) => this.cle == cle ? position : Duration.zero;

  Duration? dureeDe(String cle) => this.cle == cle ? duree : null;

  EchecLecture? echecDe(String cle) => this.cle == cle ? echec : null;

  EtatLectureVocale _avec({PhaseLecture? phase, Duration? position, Duration? duree}) => EtatLectureVocale(
        cle: cle,
        phase: phase ?? this.phase,
        position: position ?? this.position,
        duree: duree ?? this.duree,
        echec: echec,
      );

  @override
  List<Object?> get props => [cle, phase, position, duree, echec];
}

// ── Cubit ──────────────────────────────────────────────────────────────────────────────────────

/// Écoute des messages vocaux d'une conversation : un seul lecteur, donc un seul son à la fois.
/// Choisir une autre piste arrête la précédente.
///
/// Un message est téléchargé à sa première écoute (client de l'API, jeton du participant) dans le cache
/// privé de l'application, puis réécouté depuis ce fichier ; les fichiers téléchargés sont effacés à la
/// fermeture de la conversation. Les commandes du lecteur sont exécutées une à une, dans l'ordre des
/// demandes : une ouverture en retard ne peut pas passer après celle de la piste choisie ensuite.
class LectureVocaleCubit extends Cubit<EtatLectureVocale> {
  LectureVocaleCubit({
    required LecteurAudio lecteur,
    required MessageVocalRepository depot,
    required FichiersVocaux fichiers,
  })  : _lecteur = lecteur,
        _depot = depot,
        _fichiers = fichiers,
        super(const EtatLectureVocale()) {
    _abonnement = _lecteur.etats.listen(_suivre);
  }

  final LecteurAudio _lecteur;
  final MessageVocalRepository _depot;
  final FichiersVocaux _fichiers;
  late final StreamSubscription<EtatLecteur> _abonnement;

  /// Fichier téléchargé de chaque message déjà écouté.
  final Map<String, String> _telecharges = {};

  /// Tous les fichiers téléchargés, à effacer à la fermeture.
  final List<String> _fichiersEcrits = [];

  /// Incrémenté à chaque nouvelle demande : une demande plus ancienne qui se termine ne touche plus à
  /// rien.
  var _generation = 0;

  /// Le lecteur a confirmé que le son sort depuis la dernière demande de lecture : un « arrêt » signalé
  /// avant cette confirmation est un reste de l'état précédent, pas une pause.
  var _lectureConfirmee = false;

  /// Dernière commande demandée au lecteur (terminée ou non) ; `null` avant la première.
  Future<void>? _derniere;
  bool _ferme = false;

  /// La piste de l'état ([EtatLectureVocale.cle]), `null` si rien n'est actif.
  SourceVocale? _sourceActive;

  /// Joue [source], la met en pause, ou la reprend. Une autre piste active est d'abord arrêtée.
  Future<void> basculer(SourceVocale source) async {
    final courant = state;
    if (courant.cle == source.cle) {
      switch (courant.phase) {
        case PhaseLecture.chargement:
          return;
        case PhaseLecture.lecture:
          return _pause();
        case PhaseLecture.pause:
          return _reprendre();
        case PhaseLecture.arretee:
          break; // après un échec : nouvelle tentative
      }
    }
    await _jouer(source);
  }

  /// Place la lecture de [source] à [position] ; sans effet si [source] n'est pas la piste active.
  Future<void> chercher(SourceVocale source, Duration position) async {
    final courant = state;
    if (courant.cle != source.cle || !_ouverte(courant.phase)) return;
    await _commande(() => _lecteur.chercher(position));
    final apres = state;
    if (_ferme || apres.cle != source.cle || !_ouverte(apres.phase)) return;
    emit(apres._avec(position: position));
  }

  /// Arrête la piste active (téléchargement ou lecture) ; plus rien n'est actif.
  Future<void> arreter() async {
    if (state.cle == null || _ferme) return;
    _generation++;
    _sourceActive = null;
    emit(const EtatLectureVocale());
    await _sansErreur(() => _commande(_lecteur.arreter));
  }

  /// Arrête la piste active si c'est un fichier local (aperçu d'un enregistrement qui vient d'être
  /// envoyé ou supprimé) ; un message de la conversation continue.
  Future<void> arreterApercu() async {
    if (_sourceActive is SourceFichier) await arreter();
  }

  /// Met en pause la piste qui joue, s'il y en a une (application passée en arrière-plan).
  Future<void> mettreEnPause() async {
    if (state.phase == PhaseLecture.lecture) await _pause();
  }

  @override
  Future<void> close() async {
    _ferme = true;
    _generation++;
    await _abonnement.cancel();
    // Sans passer par la file : une commande qui ne répond plus (ouverture bloquée) ne doit pas retenir la
    // fermeture de la conversation. Les commandes encore en attente échouent alors sans effet (périmées).
    await _sansErreur(_lecteur.liberer);
    for (final fichier in _fichiersEcrits) {
      await _sansErreur(() => _fichiers.effacer(fichier));
    }
    return super.close();
  }

  Future<void> _jouer(SourceVocale source) async {
    final generation = ++_generation;
    final precedent = state;
    _sourceActive = source;
    _lectureConfirmee = false;
    emit(EtatLectureVocale(cle: source.cle, phase: PhaseLecture.chargement, duree: source.dureeAnnoncee));
    if (precedent.cle != null && precedent.phase != PhaseLecture.arretee) {
      // Le son précédent s'arrête tout de suite, sans attendre le téléchargement de la nouvelle piste.
      unawaited(_sansErreur(() => _commande(_lecteur.arreter)));
    }
    try {
      final chemin = await _fichierDe(source);
      if (_perimee(generation)) return;
      final duree = await _commande(() => _lecteur.ouvrir(chemin));
      if (_perimee(generation)) return;
      await _commande(_lecteur.lire);
      if (_perimee(generation)) return;
      emit(EtatLectureVocale(cle: source.cle, phase: PhaseLecture.lecture, duree: duree ?? source.dureeAnnoncee));
    } catch (erreur, pile) {
      if (_perimee(generation)) return;
      emit(EtatLectureVocale(cle: source.cle, duree: source.dureeAnnoncee, echec: _echec(erreur, pile)));
    }
  }

  /// Le fichier à jouer : celui de l'aperçu, ou le message téléchargé (une seule fois par message).
  Future<String> _fichierDe(SourceVocale source) async {
    switch (source) {
      case SourceFichier(:final chemin):
        return chemin;
      case SourceMessage(:final messageId, :final audio):
        final deja = _telecharges[messageId];
        if (deja != null) return deja;
        final octets = await _depot.lire(audio);
        if (_ferme) throw const _PageFermee();
        final chemin = await _fichiers.ecrireEcoute(octets);
        if (_ferme) {
          await _sansErreur(() => _fichiers.effacer(chemin));
          throw const _PageFermee();
        }
        _fichiersEcrits.add(chemin);
        return _telecharges[messageId] = chemin;
    }
  }

  Future<void> _pause() async {
    final cle = state.cle;
    await _commande(_lecteur.pause);
    final apres = state;
    if (_ferme || apres.cle != cle || apres.phase != PhaseLecture.lecture) return;
    emit(apres._avec(phase: PhaseLecture.pause));
  }

  Future<void> _reprendre() async {
    final cle = state.cle;
    _lectureConfirmee = false;
    await _commande(_lecteur.lire);
    final apres = state;
    if (_ferme || apres.cle != cle || apres.phase != PhaseLecture.pause) return;
    emit(apres._avec(phase: PhaseLecture.lecture));
  }

  /// Suit le lecteur pendant la lecture ou la pause de la piste active : position, durée, fin, pause
  /// imposée par le système.
  void _suivre(EtatLecteur etat) {
    final courant = state;
    if (_ferme || courant.cle == null || !_ouverte(courant.phase)) return;
    if (etat.termine) {
      _generation++;
      _sourceActive = null;
      emit(const EtatLectureVocale());
      unawaited(_sansErreur(() => _commande(_lecteur.arreter)));
      return;
    }
    if (etat.enLecture) _lectureConfirmee = true;
    final pauseImposee = courant.phase == PhaseLecture.lecture && !etat.enLecture && _lectureConfirmee;
    emit(courant._avec(
      phase: pauseImposee ? PhaseLecture.pause : null,
      position: etat.position,
      duree: etat.duree,
    ));
  }

  static bool _ouverte(PhaseLecture phase) => phase == PhaseLecture.lecture || phase == PhaseLecture.pause;

  bool _perimee(int generation) => _ferme || generation != _generation;

  /// Exécute [commande] après celles déjà demandées au lecteur (aussitôt s'il n'y en a pas). L'échec
  /// d'une commande n'empêche pas les suivantes : il est rendu à qui l'a demandée.
  Future<T> _commande<T>(Future<T> Function() commande) {
    final precedente = _derniere;
    final resultat = precedente == null ? commande() : precedente.then((_) => commande());
    _derniere = resultat.then<void>((_) {}, onError: (Object _) {});
    return resultat;
  }

  EchecLecture _echec(Object erreur, StackTrace pile) => switch (erreur) {
        NetworkFailure() => EchecLecture.horsLigne,
        ForbiddenFailure() || NotFoundFailure() => EchecLecture.indisponible,
        UnauthorizedFailure() => EchecLecture.sessionExpiree,
        LectureImpossible() => EchecLecture.illisible,
        Failure() => EchecLecture.inconnue,
        _ => _anomalie(erreur, pile),
      };

  EchecLecture _anomalie(Object erreur, StackTrace pile) {
    if (!isClosed) addError(erreur, pile);
    return EchecLecture.inconnue;
  }

  Future<void> _sansErreur(Future<void> Function() operation) async {
    try {
      await operation();
    } catch (erreur, pile) {
      if (!isClosed) addError(erreur, pile);
    }
  }
}

/// La conversation a été fermée pendant un téléchargement : rien ne doit plus être écrit ni joué.
final class _PageFermee implements Exception {
  const _PageFermee();
}
