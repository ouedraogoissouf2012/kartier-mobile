import 'package:equatable/equatable.dart';

/// Une notification de la boîte de réception in-app, avec son état lu / non lu (comme
/// `NotificationRecue` côté backend).
///
/// Le nom évite `Notification` de Flutter (`widgets.dart`), qui désigne tout autre chose.
class NotificationRecue extends Equatable {
  const NotificationRecue({
    required this.id,
    required this.titre,
    required this.message,
    required this.lue,
    required this.recueLe,
  });

  final String id;
  final String titre;
  final String message;
  final bool lue;

  /// Instant de réception, à présenter à l'heure locale de l'appareil.
  final DateTime recueLe;

  /// La même notification, lue.
  NotificationRecue marqueeLue() => lue
      ? this
      : NotificationRecue(id: id, titre: titre, message: message, lue: true, recueLe: recueLe);

  @override
  List<Object?> get props => [id, titre, message, lue, recueLe];
}
