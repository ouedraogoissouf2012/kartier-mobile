import '../entities/notification_recue.dart';

/// Boîte de réception in-app de l'utilisateur connecté.
///
/// Chaque méthode échoue avec une `Failure` typée (`core/error/failures.dart`) :
/// `NetworkFailure` hors ligne, `UnauthorizedFailure` (401), `NotFoundFailure` (404),
/// `ServerFailure` pour toute autre erreur ou une réponse incohérente.
///
/// Le marquage d'UNE notification n'existe pas : le backend ne l'expose pas encore
/// (kartier-backend #76, `PUT /notifications/{id}/lire`).
abstract class NotificationRepository {
  /// Toutes les notifications reçues, dans l'ordre du serveur (de la plus récente à la plus
  /// ancienne). Le serveur ne pagine pas cette liste (kartier-backend #32).
  Future<List<NotificationRecue>> getNotifications();

  /// Nombre de notifications non lues, sans lire la liste.
  Future<int> getNombreNonLues();

  /// Marque comme lues toutes les notifications non lues de l'utilisateur, sur le serveur.
  Future<void> marquerToutesLues();
}
