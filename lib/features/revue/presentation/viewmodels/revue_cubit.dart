import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/cause_echec_chargement.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/revue_demande.dart';
import '../../domain/entities/saisie_revue.dart';
import '../../domain/repositories/revue_repository.dart';

sealed class RevueState extends Equatable {
  const RevueState();

  @override
  List<Object?> get props => [];
}

final class RevueInitiale extends RevueState {
  const RevueInitiale();
}

/// Premier chargement : rien à montrer encore.
final class RevueChargement extends RevueState {
  const RevueChargement();
}

/// Le chargement a échoué : rien à montrer, « Réessayer » relance [RevueCubit.charger] quand la
/// cause s'y prête.
final class RevueEchec extends RevueState {
  const RevueEchec(this.cause);

  final CauseEchecChargement cause;

  @override
  List<Object?> get props => [cause];
}

/// La revue telle que le serveur la montre, éventuellement pendant l'envoi d'une note.
final class RevueChargee extends RevueState {
  const RevueChargee(this.revue, {this.envoiEnCours = false});

  final RevueDemande revue;

  /// Une note est en route : le formulaire reste affiché, mais n'envoie rien de plus.
  final bool envoiEnCours;

  @override
  List<Object?> get props => [revue, envoiEnCours];
}

/// Pourquoi une note n'a pas pu être envoyée, du point de vue de l'écran.
enum CauseEchecNotation {
  /// Serveur injoignable : rien n'est enregistré, la saisie reste pour une nouvelle tentative.
  horsLigne,

  /// Le serveur refuse la saisie (400) ; les règles de l'application auraient dû l'empêcher.
  saisieRefusee,

  /// La demande est inconnue ou n'est pas celle de l'utilisateur (404, 403).
  inaccessible,

  /// Toute autre erreur : une nouvelle tentative peut réussir.
  inconnue,
}

/// Issue d'une note demandée par l'utilisateur, pour que l'écran la lui annonce.
sealed class ResultatNotation extends Equatable {
  const ResultatNotation();

  @override
  List<Object?> get props => [];
}

/// La note est enregistrée ; la revue affichée est celle que le serveur a rendue.
final class NotationEnregistree extends ResultatNotation {
  const NotationEnregistree();
}

/// Rien n'a été envoyé : revue pas chargée, plus notable, envoi déjà en cours, ou feuille fermée
/// entre-temps. Il n'y a rien à annoncer.
final class NotationIgnoree extends ResultatNotation {
  const NotationIgnoree();
}

/// Le serveur refuse la note (409 : déjà notée, délai écoulé…) : la revue affichée a été relue, et
/// [motif] est l'explication qu'il destine à l'utilisateur, s'il en a donné une.
final class NotationRefusee extends ResultatNotation {
  const NotationRefusee(this.motif);

  final String? motif;

  @override
  List<Object?> get props => [motif];
}

/// La note n'a pas été envoyée ; la revue affichée et la saisie restent.
final class NotationEchouee extends ResultatNotation {
  const NotationEchouee(this.cause, {this.motif});

  final CauseEchecNotation cause;

  /// Explication du serveur pour une saisie refusée, s'il en a donné une.
  final String? motif;

  @override
  List<Object?> get props => [cause, motif];
}

/// Revue en double aveugle d'une demande, affichée par la feuille d'évaluation.
///
/// Le serveur fait autorité : la revue affichée est toujours celle qu'il a rendue (lecture, réponse
/// à la note, ou relecture après un refus), jamais un état déduit par l'application.
class RevueCubit extends Cubit<RevueState> {
  RevueCubit(this._depot, {required this.demandeId}) : super(const RevueInitiale());

  final RevueRepository _depot;
  final String demandeId;

  /// Premier chargement, ou nouvelle tentative après un échec. Sans effet pendant un chargement et
  /// une fois la revue affichée.
  Future<void> charger() async {
    if (state is RevueChargement || state is RevueChargee) return;
    emit(const RevueChargement());
    try {
      final revue = await _depot.consulter(demandeId);
      if (isClosed) return;
      emit(RevueChargee(revue));
    } catch (erreur, pile) {
      if (isClosed) return;
      emit(RevueEchec(_causeChargement(erreur, pile)));
    }
  }

  /// Envoie [saisie] si le serveur accepte encore une note du lecteur. Sur un refus du serveur
  /// (409), la revue est relue pour montrer son état réel.
  Future<ResultatNotation> noter(SaisieRevue saisie) async {
    final courant = state;
    if (courant is! RevueChargee || courant.envoiEnCours || !courant.revue.peutNoter) {
      return const NotationIgnoree();
    }
    emit(RevueChargee(courant.revue, envoiEnCours: true));
    try {
      final revue = await _depot.noter(demandeId, saisie);
      if (isClosed) return const NotationIgnoree();
      emit(RevueChargee(revue));
      return const NotationEnregistree();
    } on ConflictFailure catch (refus) {
      if (isClosed) return const NotationIgnoree();
      final relue = await _relire();
      if (isClosed) return const NotationIgnoree();
      emit(RevueChargee(relue ?? courant.revue));
      return NotationRefusee(refus.motif);
    } catch (erreur, pile) {
      if (isClosed) return const NotationIgnoree();
      emit(RevueChargee(courant.revue));
      return NotationEchouee(_causeNotation(erreur, pile), motif: erreur is ValidationFailure ? erreur.motif : null);
    }
  }

  /// La revue du serveur, ou `null` si elle ne peut pas être relue : la revue affichée reste alors.
  Future<RevueDemande?> _relire() async {
    try {
      return await _depot.consulter(demandeId);
    } catch (erreur, pile) {
      _signalerAnomalie(erreur, pile);
      return null;
    }
  }

  CauseEchecChargement _causeChargement(Object erreur, StackTrace pile) {
    _signalerAnomalie(erreur, pile);
    // La demande d'autrui est, pour le lecteur, introuvable : rien à réessayer. Le backend répond
    // aujourd'hui 403 pour elle et 404 pour une demande inconnue (kartier-backend #85).
    if (erreur is ForbiddenFailure) return CauseEchecChargement.introuvable;
    return CauseEchecChargement.depuis(erreur);
  }

  CauseEchecNotation _causeNotation(Object erreur, StackTrace pile) {
    _signalerAnomalie(erreur, pile);
    return switch (erreur) {
      NetworkFailure() => CauseEchecNotation.horsLigne,
      ValidationFailure() => CauseEchecNotation.saisieRefusee,
      ForbiddenFailure() || NotFoundFailure() => CauseEchecNotation.inaccessible,
      _ => CauseEchecNotation.inconnue,
    };
  }

  /// Une Failure est un échec attendu (réseau, 404…). Toute autre erreur est une anomalie :
  /// signalée à l'observateur des blocs, et l'écran reste présentable.
  void _signalerAnomalie(Object erreur, StackTrace pile) {
    if (erreur is! Failure) addError(erreur, pile);
  }
}
