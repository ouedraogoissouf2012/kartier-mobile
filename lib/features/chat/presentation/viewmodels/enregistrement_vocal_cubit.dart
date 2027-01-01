import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/plateforme/reglages_application.dart';
import '../../domain/entities/echec_enregistrement.dart';
import '../../domain/entities/enregistrement_vocal.dart';
import '../../domain/entities/message.dart';
import '../../domain/entities/regles_message_vocal.dart';
import '../../domain/repositories/message_vocal_repository.dart';
import '../../domain/services/enregistreur_vocal.dart';
import '../../domain/services/minuteur.dart';

// ── États ──────────────────────────────────────────────────────────────────────────────────────

sealed class EtatEnregistrementVocal extends Equatable {
  const EtatEnregistrementVocal();

  @override
  List<Object?> get props => [];
}

/// Rien en cours : la zone de saisie propose le micro. [echec] explique pourquoi la dernière tentative
/// n'a rien donné.
final class EnregistrementInactif extends EtatEnregistrementVocal {
  const EnregistrementInactif({this.echec});

  final EchecEnregistrement? echec;

  @override
  List<Object?> get props => [echec];
}

/// Autorisation du micro demandée au système, ou micro en cours d'ouverture.
final class DemandeMicro extends EtatEnregistrementVocal {
  const DemandeMicro();
}

/// Le micro enregistre : temps écoulé et derniers niveaux sonores, du plus ancien au plus récent.
final class EnregistrementEnCours extends EtatEnregistrementVocal {
  const EnregistrementEnCours({required this.ecoule, required this.niveaux});

  final Duration ecoule;
  final List<double> niveaux;

  @override
  List<Object?> get props => [ecoule, niveaux];
}

/// Enregistrement terminé, à écouter puis envoyer ou supprimer. [dureeMaxAtteinte] : arrêté de lui-même
/// à 60 s. [echec] : le dernier envoi a échoué.
final class EnregistrementPret extends EtatEnregistrementVocal {
  const EnregistrementPret(this.enregistrement, {this.dureeMaxAtteinte = false, this.echec});

  final EnregistrementVocal enregistrement;
  final bool dureeMaxAtteinte;
  final EchecEnvoiVocal? echec;

  @override
  List<Object?> get props => [enregistrement, dureeMaxAtteinte, echec];
}

/// Enregistrement en route vers le serveur ; [part] envoyée de 0 à 1, inconnue au départ.
final class EnvoiVocalEnCours extends EtatEnregistrementVocal {
  const EnvoiVocalEnCours(this.enregistrement, {this.part});

  final EnregistrementVocal enregistrement;
  final double? part;

  @override
  List<Object?> get props => [enregistrement, part];
}

/// Pourquoi un message vocal n'est pas parti, du point de vue de l'écran.
enum CauseEchecEnvoiVocal {
  /// Serveur injoignable : rien n'est parti, l'enregistrement reste pour une nouvelle tentative.
  horsLigne,

  /// Le serveur refuse ce fichier (400 : vide, illisible, plus de 60 s mesurées) : il faut réenregistrer.
  refuse,

  /// Au-delà de la taille acceptée (413) : il faut réenregistrer.
  tropVolumineux,

  /// Conversation inexistante ou d'autrui (403).
  accesRefuse,

  /// Jeton expiré (401).
  sessionExpiree,

  /// Toute autre erreur (5xx ; 415, défaut de l'application) : une nouvelle tentative peut réussir.
  inconnue;

  bool get peutReessayer => this == horsLigne || this == inconnue;
}

class EchecEnvoiVocal extends Equatable {
  const EchecEnvoiVocal(this.cause, {this.motif});

  final CauseEchecEnvoiVocal cause;

  /// Explication du serveur, s'il en a donné une rédigée pour l'utilisateur.
  final String? motif;

  @override
  List<Object?> get props => [cause, motif];
}

/// Issue d'un envoi demandé par l'utilisateur.
sealed class ResultatEnvoiVocal extends Equatable {
  const ResultatEnvoiVocal();

  @override
  List<Object?> get props => [];
}

/// Le message vocal est enregistré par le serveur : [message] est à afficher dans la conversation.
final class EnvoiVocalReussi extends ResultatEnvoiVocal {
  const EnvoiVocalReussi(this.message);

  final ChatMessage message;

  @override
  List<Object?> get props => [message.id];
}

/// Rien n'est parti : aucun enregistrement prêt, envoi déjà en cours, ou page fermée entre-temps.
final class EnvoiVocalIgnore extends ResultatEnvoiVocal {
  const EnvoiVocalIgnore();
}

/// L'enregistrement n'est pas parti ; il reste proposé avec [echec].
final class EnvoiVocalEchoue extends ResultatEnvoiVocal {
  const EnvoiVocalEchoue(this.echec);

  final EchecEnvoiVocal echec;

  @override
  List<Object?> get props => [echec];
}

// ── Cubit ──────────────────────────────────────────────────────────────────────────────────────

/// Enregistrement et envoi d'un message vocal dans une conversation : autorisation du micro,
/// enregistrement chronométré (arrêt automatique à 60 s), aperçu, envoi avec progression.
///
/// Le fichier de l'enregistrement vit dans le cache privé de l'application : il est effacé après
/// l'envoi, l'abandon ou la fermeture de la page. Le serveur fait autorité sur la durée (il la mesure
/// dans le fichier) ; l'application n'en déclare aucune.
class EnregistrementVocalCubit extends Cubit<EtatEnregistrementVocal> {
  EnregistrementVocalCubit({
    required this.conversationId,
    required EnregistreurVocal enregistreur,
    required MessageVocalRepository depot,
    required Minuteur minuteur,
    required ReglagesApplication reglages,
  })  : _enregistreur = enregistreur,
        _depot = depot,
        _minuteur = minuteur,
        _reglages = reglages,
        super(const EnregistrementInactif());

  final String conversationId;
  final EnregistreurVocal _enregistreur;
  final MessageVocalRepository _depot;
  final Minuteur _minuteur;
  final ReglagesApplication _reglages;

  /// Fréquence du chronomètre et de l'onde affichée.
  static const intervalleTics = Duration(milliseconds: 100);

  /// Niveaux sonores gardés pour dessiner l'onde (4 s à un niveau par tic).
  static const niveauxAffiches = 40;

  Chronometre? _chrono;
  StreamSubscription<Duration>? _tics;

  /// L'enregistrement en cours est en train de s'arrêter (arrêt, annulation, 60 s atteintes).
  bool _arretEnCours = false;

  /// La page se ferme : plus aucun état n'est émis, tout fichier rendu ensuite est effacé.
  bool _ferme = false;

  /// Demande le micro puis commence l'enregistrement. Sans effet si quelque chose est déjà en cours.
  Future<void> demarrer() async {
    if (state is! EnregistrementInactif) return;
    emit(const DemandeMicro());
    try {
      if (!await _enregistreur.autoriser()) {
        _emettre(const EnregistrementInactif(echec: AccesMicroRefuse()));
        return;
      }
      if (_ferme) return;
      await _enregistreur.demarrer();
    } on EchecEnregistrement catch (echec) {
      _emettre(EnregistrementInactif(echec: echec));
      return;
    } catch (erreur, pile) {
      _signalerAnomalie(erreur, pile);
      _emettre(const EnregistrementInactif(echec: MicroIndisponible()));
      return;
    }
    if (_ferme) {
      // Page fermée pendant l'ouverture du micro : l'enregistrement qui vient de démarrer est abandonné.
      await _sansErreur(_enregistreur.annuler);
      return;
    }
    _arretEnCours = false;
    final chrono = _chrono = _minuteur.demarrer(intervalleTics);
    _tics = chrono.tics.listen(_tic);
    emit(const EnregistrementEnCours(ecoule: Duration.zero, niveaux: []));
  }

  /// Termine l'enregistrement : il devient écoutable et envoyable, sauf s'il est vide, trop court ou
  /// trop volumineux (fichier alors effacé).
  Future<void> arreter() async {
    if (state is! EnregistrementEnCours || _arretEnCours) return;
    await _terminer(dureeMaxAtteinte: false);
  }

  /// Abandonne l'enregistrement en cours ou prêt : son fichier est effacé. Sans effet pendant l'envoi.
  Future<void> annuler() async {
    switch (state) {
      case EnregistrementEnCours():
        if (_arretEnCours) return;
        _arretEnCours = true;
        _arreterChrono();
        await _sansErreur(_enregistreur.annuler);
        _emettre(const EnregistrementInactif());
      case EnregistrementPret(:final enregistrement):
        _emettre(const EnregistrementInactif());
        await _sansErreur(() => _enregistreur.effacer(enregistrement.chemin));
      case EnregistrementInactif() || DemandeMicro() || EnvoiVocalEnCours():
        return;
    }
  }

  /// Envoie l'enregistrement prêt. Réussi : son fichier est effacé et le message rendu, à afficher.
  /// Échoué : l'enregistrement reste proposé avec la cause.
  Future<ResultatEnvoiVocal> envoyer() async {
    final courant = state;
    if (courant is! EnregistrementPret) return const EnvoiVocalIgnore();
    final enregistrement = courant.enregistrement;
    emit(EnvoiVocalEnCours(enregistrement));
    final ChatMessage message;
    try {
      message = await _depot.envoyer(
        conversationId: conversationId,
        enregistrement: enregistrement,
        progression: (part) => _signalerProgression(enregistrement, part),
      );
    } catch (erreur, pile) {
      if (_ferme) {
        await _sansErreur(() => _enregistreur.effacer(enregistrement.chemin));
        return const EnvoiVocalIgnore();
      }
      final echec = EchecEnvoiVocal(_causeEnvoi(erreur, pile), motif: _motifPresentable(erreur));
      emit(EnregistrementPret(enregistrement, echec: echec));
      return EnvoiVocalEchoue(echec);
    }
    await _sansErreur(() => _enregistreur.effacer(enregistrement.chemin));
    if (_ferme) return const EnvoiVocalIgnore();
    emit(const EnregistrementInactif());
    return EnvoiVocalReussi(message);
  }

  /// Retire l'explication du dernier échec.
  void oublierEchec() {
    if (state case EnregistrementInactif(echec: != null) when !_ferme) emit(const EnregistrementInactif());
  }

  /// Ouvre la page de Kartier dans les réglages du système (micro refusé définitivement). Faux si elle
  /// n'a pas pu s'ouvrir.
  Future<bool> ouvrirReglages() async {
    try {
      return await _reglages.ouvrir();
    } catch (erreur, pile) {
      _signalerAnomalie(erreur, pile);
      return false;
    }
  }

  @override
  Future<void> close() async {
    _ferme = true;
    final courant = state;
    _arreterChrono();
    switch (courant) {
      case EnregistrementEnCours():
        await _sansErreur(_enregistreur.annuler);
      case EnregistrementPret(:final enregistrement) || EnvoiVocalEnCours(:final enregistrement):
        await _sansErreur(() => _enregistreur.effacer(enregistrement.chemin));
      case EnregistrementInactif() || DemandeMicro():
        break;
    }
    await _sansErreur(_enregistreur.liberer);
    return super.close();
  }

  Future<void> _tic(Duration ecoule) async {
    if (state is! EnregistrementEnCours || _arretEnCours) return;
    if (ecoule >= ReglesMessageVocal.dureeMax) {
      await _terminer(dureeMaxAtteinte: true);
      return;
    }
    double niveau;
    try {
      niveau = await _enregistreur.niveau();
    } catch (_) {
      niveau = 0; // niveau momentanément illisible : silence affiché, l'enregistrement continue
    }
    final courant = state;
    if (_ferme || _arretEnCours || courant is! EnregistrementEnCours || ecoule < courant.ecoule) return;
    final niveaux = [...courant.niveaux, niveau];
    emit(EnregistrementEnCours(
      ecoule: ecoule,
      niveaux: niveaux.length > niveauxAffiches ? niveaux.sublist(niveaux.length - niveauxAffiches) : niveaux,
    ));
  }

  Future<void> _terminer({required bool dureeMaxAtteinte}) async {
    _arretEnCours = true;
    final ecoule = _chrono?.ecoule ?? Duration.zero;
    _arreterChrono();
    // Le minuteur peut signaler 60 s avec un léger retard : la durée annoncée ne dépasse pas la limite.
    final duree = ecoule > ReglesMessageVocal.dureeMax ? ReglesMessageVocal.dureeMax : ecoule;
    FichierEnregistre? rendu;
    try {
      rendu = await _enregistreur.arreter();
    } catch (erreur, pile) {
      _signalerAnomalie(erreur, pile);
    }
    final fichier = rendu;
    if (_ferme) {
      if (fichier != null) await _sansErreur(() => _enregistreur.effacer(fichier.chemin));
      return;
    }
    if (fichier == null) {
      _emettre(const EnregistrementInactif(echec: EnregistrementVide()));
      return;
    }
    final echec = ReglesMessageVocal.controler(duree: duree, taille: fichier.taille);
    if (echec != null) {
      await _sansErreur(() => _enregistreur.effacer(fichier.chemin));
      _emettre(EnregistrementInactif(echec: echec));
      return;
    }
    _emettre(EnregistrementPret(
      EnregistrementVocal(chemin: fichier.chemin, duree: duree, taille: fichier.taille),
      dureeMaxAtteinte: dureeMaxAtteinte,
    ));
  }

  void _arreterChrono() {
    _tics?.cancel();
    _tics = null;
    _chrono?.arreter();
  }

  /// Seulement tant que cet enregistrement-là est en route : une progression tardive ne revient pas sur
  /// l'issue déjà affichée.
  void _signalerProgression(EnregistrementVocal enregistrement, double part) {
    if (_ferme) return;
    if (state case EnvoiVocalEnCours(enregistrement: final enRoute) when identical(enRoute, enregistrement)) {
      emit(EnvoiVocalEnCours(enregistrement, part: part));
    }
  }

  void _emettre(EtatEnregistrementVocal etat) {
    if (!_ferme) emit(etat);
  }

  CauseEchecEnvoiVocal _causeEnvoi(Object erreur, StackTrace pile) {
    _signalerAnomalie(erreur, pile);
    return switch (erreur) {
      NetworkFailure() => CauseEchecEnvoiVocal.horsLigne,
      ValidationFailure() => CauseEchecEnvoiVocal.refuse,
      PayloadTooLargeFailure() => CauseEchecEnvoiVocal.tropVolumineux,
      ForbiddenFailure() => CauseEchecEnvoiVocal.accesRefuse,
      UnauthorizedFailure() => CauseEchecEnvoiVocal.sessionExpiree,
      _ => CauseEchecEnvoiVocal.inconnue,
    };
  }

  /// Motif du serveur rédigé pour l'utilisateur (fichier refusé, trop volumineux). Celui d'un 415
  /// (« attendu multipart/form-data ») ne parle qu'au développeur : il n'est pas repris.
  static String? _motifPresentable(Object erreur) => switch (erreur) {
        ValidationFailure(:final motif) || PayloadTooLargeFailure(:final motif) => motif,
        _ => null,
      };

  /// Opération de nettoyage (effacer, annuler, libérer) : son échec ne doit pas empêcher la suite ; il
  /// est signalé comme anomalie.
  Future<void> _sansErreur(Future<void> Function() operation) async {
    try {
      await operation();
    } catch (erreur, pile) {
      _signalerAnomalie(erreur, pile);
    }
  }

  /// Une Failure est un échec attendu (réseau, refus du serveur…) ; un refus du micro est traité à part
  /// (`EchecEnregistrement`). Toute autre erreur est une anomalie : signalée à l'observateur des blocs, et
  /// l'écran reste présentable.
  void _signalerAnomalie(Object erreur, StackTrace pile) {
    if (erreur is Failure || isClosed) return;
    addError(erreur, pile);
  }
}
