import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/cause_echec_chargement.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/notification_recue.dart';
import '../../domain/repositories/notification_repository.dart';

sealed class NotificationsState extends Equatable {
  const NotificationsState();

  @override
  List<Object?> get props => [];
}

final class NotificationsInitial extends NotificationsState {
  const NotificationsInitial();
}

/// Premier chargement : rien à montrer encore.
final class NotificationsChargement extends NotificationsState {
  const NotificationsChargement();
}

/// Le premier chargement a échoué : rien à montrer, « Réessayer » relance [NotificationsCubit.charger].
final class NotificationsEchec extends NotificationsState {
  const NotificationsEchec(this.cause);

  final CauseEchecChargement cause;

  @override
  List<Object?> get props => [cause];
}

/// Opération en cours sur une boîte déjà affichée. Une seule à la fois : une actualisation qui
/// répondrait après un marquage réafficherait des notifications déjà lues.
enum OperationNotifications { aucune, actualisation, marquage }

/// Boîte chargée (éventuellement vide), dans l'ordre du serveur.
final class NotificationsChargees extends NotificationsState {
  const NotificationsChargees(this.notifications, {this.operation = OperationNotifications.aucune});

  final List<NotificationRecue> notifications;
  final OperationNotifications operation;

  /// Nombre de non lues de la liste affichée : le compteur dit toujours ce que l'on voit.
  int get nonLues => notifications.where((notification) => !notification.lue).length;

  bool get occupee => operation != OperationNotifications.aucune;

  @override
  List<Object?> get props => [notifications, operation];
}

/// Issue d'une action demandée par l'utilisateur sur une boîte affichée, pour que la page la
/// lui annonce.
sealed class ResultatAction extends Equatable {
  const ResultatAction();

  @override
  List<Object?> get props => [];
}

final class ActionReussie extends ResultatAction {
  const ActionReussie();
}

/// Rien n'a été fait : boîte pas encore chargée, autre opération en cours, rien à marquer, ou
/// page fermée entre-temps. Il n'y a rien à annoncer.
final class ActionIgnoree extends ResultatAction {
  const ActionIgnoree();
}

final class ActionEchouee extends ResultatAction {
  const ActionEchouee(this.cause);

  final CauseEchecChargement cause;

  @override
  List<Object?> get props => [cause];
}

/// Boîte de réception affichée par la page des notifications.
class NotificationsCubit extends Cubit<NotificationsState> {
  NotificationsCubit(this._depot) : super(const NotificationsInitial());

  final NotificationRepository _depot;

  /// Premier chargement, ou nouvelle tentative après un échec. Sans effet pendant un chargement
  /// et une fois la boîte affichée (voir [actualiser]).
  Future<void> charger() async {
    if (state is NotificationsChargement || state is NotificationsChargees) return;
    emit(const NotificationsChargement());
    try {
      final notifications = await _depot.getNotifications();
      if (isClosed) return;
      emit(NotificationsChargees(notifications));
    } catch (erreur, pile) {
      if (isClosed) return;
      emit(NotificationsEchec(_cause(erreur, pile)));
    }
  }

  /// Relit la boîte sans la masquer (tirer pour actualiser) : en cas d'échec, la liste affichée
  /// reste et l'échec est rendu.
  Future<ResultatAction> actualiser() async {
    final courant = state;
    if (courant is! NotificationsChargees || courant.occupee) return const ActionIgnoree();
    emit(NotificationsChargees(courant.notifications, operation: OperationNotifications.actualisation));
    try {
      final notifications = await _depot.getNotifications();
      if (isClosed) return const ActionIgnoree();
      emit(NotificationsChargees(notifications));
      return const ActionReussie();
    } catch (erreur, pile) {
      if (isClosed) return const ActionIgnoree();
      emit(NotificationsChargees(courant.notifications));
      return ActionEchouee(_cause(erreur, pile));
    }
  }

  /// Marque toutes les notifications comme lues sur le serveur, puis dans la liste affichée.
  /// En cas d'échec, rien n'est marqué et l'échec est rendu.
  Future<ResultatAction> toutMarquerLu() async {
    final courant = state;
    if (courant is! NotificationsChargees || courant.occupee || courant.nonLues == 0) {
      return const ActionIgnoree();
    }
    emit(NotificationsChargees(courant.notifications, operation: OperationNotifications.marquage));
    try {
      await _depot.marquerToutesLues();
      if (isClosed) return const ActionIgnoree();
      emit(NotificationsChargees([for (final notification in courant.notifications) notification.marqueeLue()]));
      return const ActionReussie();
    } catch (erreur, pile) {
      if (isClosed) return const ActionIgnoree();
      emit(NotificationsChargees(courant.notifications));
      return ActionEchouee(_cause(erreur, pile));
    }
  }

  /// Une Failure est un échec attendu (réseau, 404…). Toute autre erreur est une anomalie :
  /// signalée à l'observateur des blocs, et l'écran reste présentable.
  CauseEchecChargement _cause(Object erreur, StackTrace pile) {
    if (erreur is! Failure) addError(erreur, pile);
    return CauseEchecChargement.depuis(erreur);
  }
}
