import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/plateforme/reglages_application.dart';
import '../../domain/entities/dossier_kyc.dart';
import '../../domain/entities/echec_photo.dart';
import '../../domain/entities/piece_identite.dart';
import '../../domain/entities/source_photo.dart';
import '../../domain/repositories/kyc_repository.dart';
import '../../domain/services/acquisition_photo.dart';
import '../../domain/services/preparateur_piece.dart';

// ── États ──────────────────────────────────────────────────────────────────────────────────────

sealed class EtatVerificationIdentite extends Equatable {
  const EtatVerificationIdentite();

  @override
  List<Object?> get props => [];
}

final class VerificationInitiale extends EtatVerificationIdentite {
  const VerificationInitiale();
}

/// Lecture du dossier : rien à montrer encore.
final class VerificationChargement extends EtatVerificationIdentite {
  const VerificationChargement();
}

/// Le dossier n'a pas pu être lu.
final class VerificationEchec extends EtatVerificationIdentite {
  const VerificationEchec(this.cause);

  final CauseEchecDossier cause;

  @override
  List<Object?> get props => [cause];
}

/// Le dossier tel que le serveur le montre, et où en est la pièce à envoyer.
final class VerificationAffichee extends EtatVerificationIdentite {
  const VerificationAffichee(this.dossier, this.etape);

  final DossierKyc dossier;
  final EtapePiece etape;

  @override
  List<Object?> get props => [dossier, etape];
}

/// Pourquoi le dossier n'a pas pu être lu, du point de vue de l'écran.
enum CauseEchecDossier {
  /// Serveur injoignable : vérifier la connexion, puis réessayer.
  horsLigne,

  /// Jeton expiré (401) : seule une reconnexion y remédie.
  sessionExpiree,

  /// Compte qui n'est pas un prestataire, ou désactivé (403).
  accesRefuse,

  /// Toute autre erreur : une nouvelle tentative peut réussir.
  inconnue;

  bool get peutReessayer => this == horsLigne || this == inconnue;
}

/// Où en est la pièce d'identité à envoyer.
sealed class EtapePiece extends Equatable {
  const EtapePiece();

  @override
  List<Object?> get props => [];
}

/// Aucune photo : l'écran invite à en prendre ou en choisir une. [echec] explique pourquoi la
/// dernière tentative n'a rien donné.
final class AucunePiece extends EtapePiece {
  const AucunePiece({this.echec});

  final EchecPhoto? echec;

  @override
  List<Object?> get props => [echec];
}

/// Photo obtenue, en cours de préparation (redressement, réduction, réencodage).
final class PreparationPiece extends EtapePiece {
  const PreparationPiece();
}

/// Pièce prête : l'écran la montre avant l'envoi. [echec] : le dernier envoi a échoué.
final class PiecePrete extends EtapePiece {
  const PiecePrete(this.piece, {this.echec});

  final PieceIdentite piece;
  final EchecEnvoi? echec;

  @override
  List<Object?> get props => [piece, echec];
}

/// Pièce en route ; [part] envoyée de 0 à 1, inconnue au départ.
final class EnvoiPiece extends EtapePiece {
  const EnvoiPiece(this.piece, {this.part});

  final PieceIdentite piece;
  final double? part;

  @override
  List<Object?> get props => [piece, part];
}

/// Pourquoi une pièce n'a pas pu être envoyée, du point de vue de l'écran.
enum CauseEchecEnvoi {
  /// Serveur injoignable : rien n'est parti, la pièce reste pour une nouvelle tentative.
  horsLigne,

  /// Le serveur refuse cette pièce (400 : vide, format non accepté) : il faut en choisir une autre.
  pieceRefusee,

  /// Au-delà de la taille acceptée (413) : il faut en choisir une autre.
  tropVolumineuse,

  /// Jeton expiré (401).
  sessionExpiree,

  /// Compte qui n'est pas un prestataire, ou désactivé (403).
  accesRefuse,

  /// Toute autre erreur (5xx ; 415, défaut de l'application) : une nouvelle tentative peut réussir.
  inconnue;

  bool get peutReessayer => this == horsLigne || this == inconnue;
}

class EchecEnvoi extends Equatable {
  const EchecEnvoi(this.cause, {this.motif});

  final CauseEchecEnvoi cause;

  /// Explication du serveur, s'il en a donné une.
  final String? motif;

  @override
  List<Object?> get props => [cause, motif];
}

/// Issue d'un envoi demandé par l'utilisateur, pour que l'écran la lui annonce.
sealed class ResultatEnvoi extends Equatable {
  const ResultatEnvoi();

  @override
  List<Object?> get props => [];
}

/// La pièce est enregistrée ; le dossier affiché, en attente d'examen, est celui rendu par le serveur.
final class EnvoiReussi extends ResultatEnvoi {
  const EnvoiReussi();
}

/// Rien n'a été envoyé : aucune pièce prête, envoi déjà en cours, ou page fermée entre-temps.
final class EnvoiIgnore extends ResultatEnvoi {
  const EnvoiIgnore();
}

/// Le serveur refuse l'envoi dans l'état actuel du dossier (409 : examen en cours, identité déjà
/// vérifiée) : le dossier affiché a été relu, [motif] est l'explication du serveur.
final class EnvoiRefuse extends ResultatEnvoi {
  const EnvoiRefuse(this.motif);

  final String? motif;

  @override
  List<Object?> get props => [motif];
}

/// La pièce n'est pas partie ; elle reste affichée avec [echec].
final class EnvoiEchoue extends ResultatEnvoi {
  const EnvoiEchoue(this.echec);

  final EchecEnvoi echec;

  @override
  List<Object?> get props => [echec];
}

// ── Cubit ──────────────────────────────────────────────────────────────────────────────────────

/// Vérification d'identité du prestataire : son dossier, puis la photo de sa pièce, de la prise de
/// vue à l'envoi.
///
/// Le serveur fait autorité : le dossier affiché est toujours celui qu'il a rendu (lecture, réponse
/// à l'envoi, ou relecture après un refus), et une pièce ne se propose que si le dossier le permet.
/// La pièce ne vit qu'en mémoire, dans l'état : elle disparaît avec la page.
class VerificationIdentiteCubit extends Cubit<EtatVerificationIdentite> {
  VerificationIdentiteCubit({
    required KycRepository depot,
    required AcquisitionPhoto acquisition,
    required PreparateurPiece preparateur,
    required ReglagesApplication reglages,
  })  : _depot = depot,
        _acquisition = acquisition,
        _preparateur = preparateur,
        _reglages = reglages,
        super(const VerificationInitiale());

  final KycRepository _depot;
  final AcquisitionPhoto _acquisition;
  final PreparateurPiece _preparateur;
  final ReglagesApplication _reglages;

  /// Un sélecteur ou l'appareil photo est ouvert : ni autre prise, ni envoi.
  bool _priseEnCours = false;

  /// Premier chargement, ou nouvelle tentative après un échec ; sans effet pendant un chargement et
  /// une fois le dossier affiché. Reprend ensuite la photo d'une prise de vue interrompue par l'arrêt
  /// de l'application, s'il y en a une.
  Future<void> charger() async {
    if (state is VerificationChargement || state is VerificationAffichee) return;
    emit(const VerificationChargement());
    final DossierKyc dossier;
    try {
      dossier = await _depot.consulter();
    } catch (erreur, pile) {
      if (isClosed) return;
      emit(VerificationEchec(_causeDossier(erreur, pile)));
      return;
    }
    if (isClosed) return;
    emit(VerificationAffichee(dossier, const AucunePiece()));
    await _reprendrePhotoPerdue();
  }

  /// Prend ou fait choisir une photo, puis la prépare. Sans effet si le dossier ne permet pas
  /// d'envoi, ou pendant une prise, une préparation ou un envoi. Si l'utilisateur renonce, rien ne
  /// change (une pièce déjà prête reste).
  Future<void> choisirPhoto(SourcePhoto source) async {
    final courant = state;
    if (courant is! VerificationAffichee || !courant.dossier.permetSoumission || _priseEnCours) return;
    if (courant.etape is PreparationPiece || courant.etape is EnvoiPiece) return;
    _priseEnCours = true;
    final Uint8List? photo;
    try {
      photo = await _acquisition.prendre(source);
    } on EchecPhoto catch (echec) {
      _afficherEtape(AucunePiece(echec: echec));
      return;
    } finally {
      _priseEnCours = false;
    }
    if (photo == null || isClosed) return;
    await _preparer(photo);
  }

  /// Retire la pièce prête : elle quitte l'écran et la mémoire.
  void retirerPhoto() {
    final courant = state;
    if (courant is VerificationAffichee && courant.etape is PiecePrete) _afficherEtape(const AucunePiece());
  }

  /// Envoie la pièce prête. Sur un refus du serveur (409), le dossier est relu pour montrer son état
  /// réel ; sur tout autre échec, la pièce reste affichée avec la cause.
  Future<ResultatEnvoi> envoyer() async {
    final courant = state;
    if (courant is! VerificationAffichee || _priseEnCours || !courant.dossier.permetSoumission) {
      return const EnvoiIgnore();
    }
    final etape = courant.etape;
    if (etape is! PiecePrete) return const EnvoiIgnore();
    final piece = etape.piece;
    emit(VerificationAffichee(courant.dossier, EnvoiPiece(piece)));
    try {
      final dossier = await _depot.soumettre(piece, progression: (part) => _signalerProgression(piece, part));
      if (isClosed) return const EnvoiIgnore();
      emit(VerificationAffichee(dossier, const AucunePiece()));
      return const EnvoiReussi();
    } on ConflictFailure catch (refus) {
      if (isClosed) return const EnvoiIgnore();
      final relu = await _relire() ?? courant.dossier;
      if (isClosed) return const EnvoiIgnore();
      emit(VerificationAffichee(relu, relu.permetSoumission ? PiecePrete(piece) : const AucunePiece()));
      return EnvoiRefuse(refus.motif);
    } catch (erreur, pile) {
      if (isClosed) return const EnvoiIgnore();
      final echec = EchecEnvoi(_causeEnvoi(erreur, pile), motif: _motifPresentable(erreur));
      emit(VerificationAffichee(courant.dossier, PiecePrete(piece, echec: echec)));
      return EnvoiEchoue(echec);
    }
  }

  /// Ouvre la page de Kartier dans les réglages du système (accès à l'appareil photo refusé). Faux si
  /// elle n'a pas pu s'ouvrir.
  Future<bool> ouvrirReglages() async {
    try {
      return await _reglages.ouvrir();
    } catch (erreur, pile) {
      addError(erreur, pile);
      return false;
    }
  }

  /// La photo d'une prise de vue interrompue est toujours consommée (son fichier temporaire est alors
  /// effacé), mais proposée seulement si le dossier permet un envoi et que l'utilisateur n'a pas déjà
  /// ouvert l'appareil photo ou le sélecteur entre-temps : sa nouvelle photo l'emporte. Un échec de cette
  /// prise-là n'a rien à reprendre : il n'est pas affiché.
  Future<void> _reprendrePhotoPerdue() async {
    final Uint8List? photo;
    try {
      photo = await _acquisition.recupererPhotoPerdue();
    } on EchecPhoto {
      return;
    } catch (erreur, pile) {
      if (!isClosed) addError(erreur, pile);
      return;
    }
    final courant = state;
    if (photo == null || isClosed || _priseEnCours || courant is! VerificationAffichee) return;
    if (!courant.dossier.permetSoumission || courant.etape != const AucunePiece()) return;
    await _preparer(photo);
  }

  Future<void> _preparer(Uint8List photo) async {
    _afficherEtape(const PreparationPiece());
    final PieceIdentite piece;
    try {
      piece = await _preparateur.preparer(photo);
    } on EchecPhoto catch (echec) {
      _afficherEtape(AucunePiece(echec: echec));
      return;
    } catch (erreur, pile) {
      // Isolat interrompu, mémoire épuisée… : la photo n'a pas pu être lue.
      if (!isClosed) addError(erreur, pile);
      _afficherEtape(const AucunePiece(echec: PhotoIntrouvable()));
      return;
    }
    _afficherEtape(PiecePrete(piece));
  }

  /// Seulement tant que cette pièce-là est en route : une progression tardive ne revient pas sur
  /// l'issue déjà affichée.
  void _signalerProgression(PieceIdentite piece, double part) {
    if (isClosed) return;
    if (state case VerificationAffichee(:final dossier, etape: EnvoiPiece(piece: final enRoute))
        when identical(enRoute, piece)) {
      emit(VerificationAffichee(dossier, EnvoiPiece(piece, part: part)));
    }
  }

  /// Change l'étape en gardant le dossier affiché ; rien si la page est fermée.
  void _afficherEtape(EtapePiece etape) {
    if (isClosed) return;
    final courant = state;
    if (courant is VerificationAffichee) emit(VerificationAffichee(courant.dossier, etape));
  }

  /// Le dossier du serveur, ou `null` s'il ne peut pas être relu : le dossier affiché reste alors.
  Future<DossierKyc?> _relire() async {
    try {
      return await _depot.consulter();
    } catch (erreur, pile) {
      _signalerAnomalie(erreur, pile);
      return null;
    }
  }

  CauseEchecDossier _causeDossier(Object erreur, StackTrace pile) {
    _signalerAnomalie(erreur, pile);
    return switch (erreur) {
      NetworkFailure() => CauseEchecDossier.horsLigne,
      UnauthorizedFailure() => CauseEchecDossier.sessionExpiree,
      ForbiddenFailure() => CauseEchecDossier.accesRefuse,
      _ => CauseEchecDossier.inconnue,
    };
  }

  CauseEchecEnvoi _causeEnvoi(Object erreur, StackTrace pile) {
    _signalerAnomalie(erreur, pile);
    return switch (erreur) {
      NetworkFailure() => CauseEchecEnvoi.horsLigne,
      ValidationFailure() => CauseEchecEnvoi.pieceRefusee,
      PayloadTooLargeFailure() => CauseEchecEnvoi.tropVolumineuse,
      UnauthorizedFailure() => CauseEchecEnvoi.sessionExpiree,
      ForbiddenFailure() => CauseEchecEnvoi.accesRefuse,
      _ => CauseEchecEnvoi.inconnue,
    };
  }

  /// Motif du serveur rédigé pour le prestataire (pièce refusée, trop volumineuse). Celui d'un 415
  /// (« attendu multipart/form-data ») ne parle qu'au développeur : il n'est pas repris.
  static String? _motifPresentable(Object erreur) => switch (erreur) {
        ValidationFailure(:final motif) || PayloadTooLargeFailure(:final motif) => motif,
        _ => null,
      };

  /// Une Failure est un échec attendu (réseau, refus…). Toute autre erreur est une anomalie :
  /// signalée à l'observateur des blocs, et l'écran reste présentable.
  void _signalerAnomalie(Object erreur, StackTrace pile) {
    if (erreur is! Failure && !isClosed) addError(erreur, pile);
  }
}
