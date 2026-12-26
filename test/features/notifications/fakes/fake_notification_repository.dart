import 'dart:async';

import 'package:kartier_mobile/features/notifications/domain/entities/notification_recue.dart';
import 'package:kartier_mobile/features/notifications/domain/repositories/notification_repository.dart';

import 'notifications_exemples.dart';

/// Substitut en mémoire de [NotificationRepository], qui se comporte comme le serveur : la boîte
/// est relue à chaque lecture, le comptage la reflète, le marquage la met à jour.
///
/// Erreurs programmables (Failure, ou erreur inattendue) et appels retenus à la demande, pour
/// observer les états intermédiaires et les courses entre requêtes.
class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository({List<NotificationRecue>? notifications})
      : notifications = notifications ?? boiteDeReception();

  /// Boîte du serveur.
  List<NotificationRecue> notifications;

  /// Levées, quand elles ne sont pas nulles, à la place de la réponse.
  Object? erreurLecture;
  Object? erreurCompteur;
  Object? erreurMarquage;

  /// Si elles sont fixées, la lecture (ou le marquage) attend qu'elles soient complétées.
  Completer<void>? lectureRetenue;
  Completer<void>? marquageRetenu;

  /// Comptages retenus, consommés dans l'ordre des appels. Le nombre renvoyé est celui du serveur
  /// au moment de l'appel : une réponse lente livre donc un état périmé, comme sur le réseau.
  final List<Completer<void>> comptagesRetenus = [];

  int nbLectures = 0;
  int nbComptages = 0;
  int nbMarquages = 0;

  @override
  Future<List<NotificationRecue>> getNotifications() async {
    nbLectures++;
    final instantane = List.of(notifications);
    final retenue = lectureRetenue;
    if (retenue != null) await retenue.future;
    final erreur = erreurLecture;
    if (erreur != null) throw erreur;
    return instantane;
  }

  @override
  Future<int> getNombreNonLues() async {
    nbComptages++;
    final instantane = notifications.where((notification) => !notification.lue).length;
    if (comptagesRetenus.isNotEmpty) await comptagesRetenus.removeAt(0).future;
    final erreur = erreurCompteur;
    if (erreur != null) throw erreur;
    return instantane;
  }

  @override
  Future<void> marquerToutesLues() async {
    nbMarquages++;
    final retenu = marquageRetenu;
    if (retenu != null) await retenu.future;
    final erreur = erreurMarquage;
    if (erreur != null) throw erreur;
    notifications = [for (final notification in notifications) notification.marqueeLue()];
  }
}
