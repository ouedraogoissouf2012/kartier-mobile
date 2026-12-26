import 'package:equatable/equatable.dart';

import '../domain/entities/notification_recue.dart';

/// Une notification et son horodatage tel qu'affiché dans sa rubrique.
class NotificationDatee extends Equatable {
  const NotificationDatee(this.notification, this.horodatage);

  final NotificationRecue notification;

  /// « 14:05 » aujourd'hui et hier, « Mercredi, 14:05 » cette semaine, « 1er décembre, 09:00 »
  /// au-delà (l'année est portée par la rubrique).
  final String horodatage;

  @override
  List<Object?> get props => [notification, horodatage];
}

/// Une rubrique de la liste (« Aujourd’hui », « Hier », « Cette semaine », un mois) et ses
/// notifications, de la plus récente à la plus ancienne.
class GroupeNotifications extends Equatable {
  const GroupeNotifications(this.libelle, this.elements);

  final String libelle;
  final List<NotificationDatee> elements;

  @override
  List<Object?> get props => [libelle, elements];
}

/// Conversion par défaut d'un instant vers l'heure locale de l'appareil.
DateTime heureDeLAppareil(DateTime instant) => instant.toLocal();

/// Range [notifications] par jour civil de l'appareil, à la date [maintenant] :
/// « Aujourd’hui », « Hier », « Cette semaine » (depuis le lundi, convention française), puis un
/// groupe par mois (« Décembre », « Décembre 2025 » pour une autre année).
///
/// Les notifications sont triées de la plus récente à la plus ancienne, sans se fier à l'ordre
/// reçu (à instant égal, l'ordre reçu est gardé). Une date à venir (horloge du serveur en avance)
/// est rangée dans « Aujourd’hui ».
///
/// Les jours sont comparés en dates civiles, jamais en durées de 24 h : un passage à l'heure d'été
/// de l'appareil ne déplace aucune notification de rubrique. [versHeureLocale] remplace la
/// conversion de l'appareil (tests d'un autre fuseau).
List<GroupeNotifications> regrouperParJour(
  List<NotificationRecue> notifications, {
  required DateTime maintenant,
  DateTime Function(DateTime instant) versHeureLocale = heureDeLAppareil,
}) {
  final aujourdhui = _jourCivil(versHeureLocale(maintenant));
  final triees = [for (var i = 0; i < notifications.length; i++) (rang: i, notification: notifications[i])]
    ..sort((a, b) {
      final ordre = b.notification.recueLe.compareTo(a.notification.recueLe);
      return ordre != 0 ? ordre : a.rang.compareTo(b.rang);
    });

  // Triées, les notifications d'une même rubrique se suivent : une rubrique s'ouvre à chaque
  // changement de libellé.
  final rubriques = <(String, List<NotificationDatee>)>[];
  for (final (rang: _, :notification) in triees) {
    final heureLocale = versHeureLocale(notification.recueLe);
    final (libelle, horodatage) = _rubrique(heureLocale, aujourdhui);
    if (rubriques.isEmpty || rubriques.last.$1 != libelle) rubriques.add((libelle, []));
    rubriques.last.$2.add(NotificationDatee(notification, horodatage));
  }
  return [for (final (libelle, elements) in rubriques) GroupeNotifications(libelle, List.unmodifiable(elements))];
}

/// Libellé de la rubrique et horodatage d'une notification reçue à [heureLocale].
(String, String) _rubrique(DateTime heureLocale, DateTime aujourdhui) {
  final heure = _heure(heureLocale);
  final joursEcoules = aujourdhui.difference(_jourCivil(heureLocale)).inDays;
  if (joursEcoules <= 0) return ('Aujourd’hui', heure);
  if (joursEcoules == 1) return ('Hier', heure);
  // `weekday` : 1 le lundi, 7 le dimanche. Le lundi de cette semaine est à `weekday - 1` jours.
  if (joursEcoules < aujourdhui.weekday) {
    return ('Cette semaine', '${_joursSemaine[heureLocale.weekday - 1]}, $heure');
  }

  final mois = _mois[heureLocale.month - 1];
  final nomDuMois = '${mois[0].toUpperCase()}${mois.substring(1)}';
  final libelle = heureLocale.year == aujourdhui.year ? nomDuMois : '$nomDuMois ${heureLocale.year}';
  final jour = heureLocale.day == 1 ? '1er' : '${heureLocale.day}';
  return (libelle, '$jour $mois, $heure');
}

/// Date civile seule, en UTC pour que la différence entre deux dates fasse des jours entiers.
DateTime _jourCivil(DateTime heureLocale) => DateTime.utc(heureLocale.year, heureLocale.month, heureLocale.day);

String _heure(DateTime heureLocale) =>
    '${heureLocale.hour.toString().padLeft(2, '0')}:${heureLocale.minute.toString().padLeft(2, '0')}';

const _joursSemaine = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];

const _mois = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];
