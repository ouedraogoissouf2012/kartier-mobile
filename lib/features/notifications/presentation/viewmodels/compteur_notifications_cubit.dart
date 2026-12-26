import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../domain/repositories/notification_repository.dart';

/// Nombre de notifications non lues, pour la pastille de l'accueil. Lu par
/// `GET /notifications/count`, sans charger la liste.
///
/// Une pastille n'affiche pas d'erreur : en cas d'échec, la dernière valeur connue reste.
class CompteurNotificationsCubit extends Cubit<int> {
  CompteurNotificationsCubit(this._depot) : super(0);

  final NotificationRepository _depot;

  /// Numéro de la dernière lecture demandée : seule sa réponse compte. Une lecture plus ancienne
  /// qui répondrait après (réseau lent) livrerait un nombre périmé, par exemple d'avant un
  /// « Tout marquer comme lu ».
  int _derniereLecture = 0;

  Future<void> actualiser() async {
    final lecture = ++_derniereLecture;
    try {
      final nonLues = await _depot.getNombreNonLues();
      if (isClosed || lecture != _derniereLecture) return;
      emit(nonLues);
    } catch (erreur, pile) {
      if (isClosed || lecture != _derniereLecture) return;
      // Une Failure est un échec attendu (hors ligne…). Toute autre erreur est une anomalie.
      if (erreur is! Failure) addError(erreur, pile);
    }
  }
}
