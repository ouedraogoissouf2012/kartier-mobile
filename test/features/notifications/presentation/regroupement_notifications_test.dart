import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/notifications/domain/entities/notification_recue.dart';
import 'package:kartier_mobile/features/notifications/presentation/regroupement_notifications.dart';

import '../fakes/notifications_exemples.dart';

/// Une ligne par rubrique : « Libellé: id horodatage, id horodatage ».
List<String> _resume(List<GroupeNotifications> groupes) => [
      for (final groupe in groupes)
        '${groupe.libelle}: '
            '${groupe.elements.map((element) => '${element.notification.id} ${element.horodatage}').join(', ')}',
    ];

/// Notification [id] reçue à l'heure murale [recueA] de l'appareil.
NotificationRecue _recue(String id, DateTime recueA) => notificationDeTest(id: id, recueA: recueA);

List<String> _rubriques(List<NotificationRecue> notifications, DateTime maintenant) =>
    _resume(regrouperParJour(notifications, maintenant: maintenant));

void main() {
  // Décembre 2026 : lundi 21, mercredi 23, vendredi 25, samedi 26, dimanche 27, lundi 28.
  final samedi = DateTime(2026, 12, 26, 10);

  group('rubriques', () {
    test('boîte complète : Aujourd’hui, Hier, Cette semaine, puis un groupe par mois', () {
      expect(_rubriques(boiteDeReception(), samedi), [
        'Aujourd’hui: n-1 09:30, n-2 08:05',
        'Hier: n-3 18:45',
        'Cette semaine: n-4 Mercredi, 14:05',
        'Décembre: n-5 1er décembre, 09:00',
        'Novembre: n-6 30 novembre, 16:20',
        'Décembre 2025: n-7 31 décembre, 23:59',
      ]);
    });

    test('aucune notification : aucune rubrique', () {
      expect(regrouperParJour(const [], maintenant: samedi), isEmpty);
    });

    test('ordre reçu ignoré : du plus récent au plus ancien ; à égalité, l’ordre reçu est gardé', () {
      final notifications = [
        _recue('ancienne', DateTime(2026, 12, 20, 8)),
        _recue('a', DateTime(2026, 12, 26, 9)),
        _recue('recente', DateTime(2026, 12, 26, 9, 45)),
        _recue('b', DateTime(2026, 12, 26, 9)),
        _recue('hier', DateTime(2026, 12, 25, 7)),
        _recue('c', DateTime(2026, 12, 26, 9)),
      ];

      expect(_rubriques(notifications, samedi), [
        'Aujourd’hui: recente 09:45, a 09:00, b 09:00, c 09:00',
        'Hier: hier 07:00',
        'Décembre: ancienne 20 décembre, 08:00',
      ]);
    });

    test('grande boîte à instants égaux : l’ordre reçu est gardé tel quel', () {
      // Au-delà de 32 éléments, `List.sort` de Dart n'est plus un tri par insertion (stable) :
      // seul le départage par rang garde l'ordre reçu.
      final ids = [for (var i = 0; i < 80; i++) 'n${(i * 37) % 80}'];
      final notifications = [for (final id in ids) _recue(id, DateTime(2026, 12, 26, 9))];

      final groupes = regrouperParJour(notifications, maintenant: samedi);

      expect(groupes.single.elements.map((element) => element.notification.id), ids);
    });

    test('la liste reçue n’est pas modifiée', () {
      final notifications = [_recue('ancienne', DateTime(2026, 12, 1)), _recue('recente', DateTime(2026, 12, 26))];

      regrouperParJour(notifications, maintenant: samedi);

      expect(notifications.map((notification) => notification.id), ['ancienne', 'recente']);
    });
  });

  group('frontières de minuit (heure de l’appareil)', () {
    test('à minuit pile : 00:00:00 du jour est aujourd’hui, 23:59:59,999 la veille est hier', () {
      final notifications = [
        _recue('minuit', DateTime(2026, 12, 26)),
        _recue('veille', DateTime(2026, 12, 25, 23, 59, 59, 999)),
      ];

      expect(_rubriques(notifications, DateTime(2026, 12, 26)), [
        'Aujourd’hui: minuit 00:00',
        'Hier: veille 23:59',
      ]);
    });

    test('à 23:59:59,999 : 00:00 du jour est encore aujourd’hui', () {
      final notifications = [
        _recue('matin', DateTime(2026, 12, 26)),
        _recue('veille', DateTime(2026, 12, 25, 23, 59, 59, 999)),
      ];

      expect(_rubriques(notifications, DateTime(2026, 12, 26, 23, 59, 59, 999)), [
        'Aujourd’hui: matin 00:00',
        'Hier: veille 23:59',
      ]);
    });

    test('hier commence à 00:00 la veille ; juste avant, c’est avant-hier (cette semaine)', () {
      final notifications = [
        _recue('debut-hier', DateTime(2026, 12, 25)),
        _recue('avant-hier', DateTime(2026, 12, 24, 23, 59, 59, 999)),
      ];

      expect(_rubriques(notifications, samedi), [
        'Hier: debut-hier 00:00',
        'Cette semaine: avant-hier Jeudi, 23:59',
      ]);
    });

    test('passé minuit, la notification de 23:59 passe d’aujourd’hui à hier', () {
      final notifications = [_recue('tard', DateTime(2026, 12, 25, 23, 59))];

      expect(_rubriques(notifications, DateTime(2026, 12, 25, 23, 59, 30)), ['Aujourd’hui: tard 23:59']);
      expect(_rubriques(notifications, DateTime(2026, 12, 26, 0, 0, 30)), ['Hier: tard 23:59']);
    });
  });

  group('semaine en cours (du lundi au dimanche)', () {
    test('samedi : lundi 00:00 est cette semaine ; dimanche 23:59:59,999 d’avant est dans le mois', () {
      final notifications = [
        _recue('lundi', DateTime(2026, 12, 21)),
        _recue('dimanche', DateTime(2026, 12, 20, 23, 59, 59, 999)),
      ];

      expect(_rubriques(notifications, samedi), [
        'Cette semaine: lundi Lundi, 00:00',
        'Décembre: dimanche 20 décembre, 23:59',
      ]);
    });

    test('dimanche : la semaine remonte au lundi précédent', () {
      final notifications = [
        _recue('vendredi', DateTime(2026, 12, 25, 12)),
        _recue('lundi', DateTime(2026, 12, 21, 12)),
        _recue('dimanche-avant', DateTime(2026, 12, 20, 12)),
      ];

      expect(_rubriques(notifications, DateTime(2026, 12, 27, 12)), [
        'Cette semaine: vendredi Vendredi, 12:00, lundi Lundi, 12:00',
        'Décembre: dimanche-avant 20 décembre, 12:00',
      ]);
    });

    test('lundi : dimanche reste « Hier », samedi passe dans le mois, aucune « Cette semaine »', () {
      final notifications = [
        _recue('dimanche', DateTime(2026, 12, 27, 12)),
        _recue('samedi', DateTime(2026, 12, 26, 12)),
      ];

      expect(_rubriques(notifications, DateTime(2026, 12, 28, 9)), [
        'Hier: dimanche 12:00',
        'Décembre: samedi 26 décembre, 12:00',
      ]);
    });

    test('mardi : lundi est « Hier », dimanche passe dans le mois', () {
      final notifications = [
        _recue('lundi', DateTime(2026, 12, 28, 12)),
        _recue('dimanche', DateTime(2026, 12, 27, 12)),
      ];

      expect(_rubriques(notifications, DateTime(2026, 12, 29, 9)), [
        'Hier: lundi 12:00',
        'Décembre: dimanche 27 décembre, 12:00',
      ]);
    });

    test('semaine à cheval sur deux années', () {
      final notifications = [
        _recue('premier-janvier', DateTime(2027, 1, 1, 10)),
        _recue('saint-sylvestre', DateTime(2026, 12, 31, 22)),
        _recue('lundi', DateTime(2026, 12, 28, 8)),
        _recue('dimanche', DateTime(2026, 12, 27, 8)),
      ];

      // Samedi 2 janvier 2027 : la semaine a commencé le lundi 28 décembre 2026.
      expect(_rubriques(notifications, DateTime(2027, 1, 2, 9)), [
        'Hier: premier-janvier 10:00',
        'Cette semaine: saint-sylvestre Jeudi, 22:00, lundi Lundi, 08:00',
        'Décembre 2026: dimanche 27 décembre, 08:00',
      ]);
    });

    test('jours de la semaine nommés en français', () {
      final notifications = [
        for (var jour = 25; jour >= 21; jour--) _recue('j$jour', DateTime(2026, 12, jour, 12)),
      ];

      // Dimanche 27 : samedi 26 est « Hier », la semaine couvre lundi 21 à vendredi 25.
      expect(_rubriques(notifications, DateTime(2026, 12, 27, 13)), [
        'Cette semaine: j25 Vendredi, 12:00, j24 Jeudi, 12:00, j23 Mercredi, 12:00, '
            'j22 Mardi, 12:00, j21 Lundi, 12:00',
      ]);
    });
  });

  group('mois', () {
    test('l’année n’est écrite que si elle diffère de l’année en cours', () {
      final notifications = [
        _recue('novembre', DateTime(2026, 11, 2, 8)),
        _recue('novembre-2025', DateTime(2025, 11, 2, 8)),
      ];

      expect(_rubriques(notifications, samedi), [
        'Novembre: novembre 2 novembre, 08:00',
        'Novembre 2025: novembre-2025 2 novembre, 08:00',
      ]);
    });

    test('les douze mois nommés en français, un groupe chacun', () {
      final notifications = [
        for (var mois = 12; mois >= 1; mois--) _recue('m$mois', DateTime(2025, mois, 15, 12)),
      ];

      expect(regrouperParJour(notifications, maintenant: samedi).map((groupe) => groupe.libelle), [
        'Décembre 2025',
        'Novembre 2025',
        'Octobre 2025',
        'Septembre 2025',
        'Août 2025',
        'Juillet 2025',
        'Juin 2025',
        'Mai 2025',
        'Avril 2025',
        'Mars 2025',
        'Février 2025',
        'Janvier 2025',
      ]);
      expect(_resume(regrouperParJour(notifications, maintenant: samedi)).first,
          'Décembre 2025: m12 15 décembre, 12:00');
      expect(_resume(regrouperParJour(notifications, maintenant: samedi)).last,
          'Janvier 2025: m1 15 janvier, 12:00');
    });

    test('« 1er » pour le premier jour du mois, le nombre seul ensuite', () {
      final notifications = [
        _recue('deux', DateTime(2026, 11, 2, 9, 5)),
        _recue('premier', DateTime(2026, 11, 1, 9, 5)),
      ];

      expect(_rubriques(notifications, samedi), ['Novembre: deux 2 novembre, 09:05, premier 1er novembre, 09:05']);
    });
  });

  group('horodatage', () {
    test('heures et minutes toujours sur deux chiffres', () {
      final notifications = [
        _recue('soir', DateTime(2026, 12, 26, 9, 59)),
        _recue('matin', DateTime(2026, 12, 26, 0, 5)),
      ];

      expect(_rubriques(notifications, samedi), ['Aujourd’hui: soir 09:59, matin 00:05']);
    });

    test('heure à venir (horloge du serveur en avance) : rangée dans « Aujourd’hui »', () {
      final notifications = [_recue('futur', DateTime(2026, 12, 27, 1))];

      expect(_rubriques(notifications, samedi), ['Aujourd’hui: futur 01:00']);
    });
  });

  group('fuseau de l’appareil', () {
    /// Conversion d'un appareil réglé sur UTC + [decalage] (sans heure d'été).
    DateTime Function(DateTime) appareilA(Duration decalage) =>
        (instant) => instant.toUtc().add(decalage);

    test('UTC+1 (diaspora à Paris) : reçue le 25 à 23:30 UTC, c’est aujourd’hui à 00:30', () {
      final notifications = [
        NotificationRecue(
          id: 'paris',
          titre: 't',
          message: 'm',
          lue: false,
          recueLe: DateTime.utc(2026, 12, 25, 23, 30),
        ),
      ];

      final groupes = regrouperParJour(
        notifications,
        maintenant: DateTime.utc(2026, 12, 26, 9),
        versHeureLocale: appareilA(const Duration(hours: 1)),
      );

      expect(_resume(groupes), ['Aujourd’hui: paris 00:30']);
    });

    test('UTC−5 : reçue le 26 à 03:00 UTC, c’est hier à 22:00', () {
      final notifications = [
        NotificationRecue(
          id: 'montreal',
          titre: 't',
          message: 'm',
          lue: false,
          recueLe: DateTime.utc(2026, 12, 26, 3),
        ),
      ];

      final groupes = regrouperParJour(
        notifications,
        maintenant: DateTime.utc(2026, 12, 26, 15),
        versHeureLocale: appareilA(const Duration(hours: -5)),
      );

      expect(_resume(groupes), ['Hier: montreal 22:00']);
    });

    test('« maintenant » converti lui aussi : à 00:30 sur l’appareil (23:30 UTC la veille), '
        'une notification de 23:00 est d’hier', () {
      final notifications = [
        NotificationRecue(
          id: 'veille',
          titre: 't',
          message: 'm',
          lue: false,
          recueLe: DateTime.utc(2026, 12, 25, 22),
        ),
      ];

      final groupes = regrouperParJour(
        notifications,
        maintenant: DateTime.utc(2026, 12, 25, 23, 30),
        versHeureLocale: appareilA(const Duration(hours: 1)),
      );

      expect(_resume(groupes), ['Hier: veille 23:00']);
    });

    test('par défaut, l’heure locale du système : un instant UTC est rendu à l’heure murale', () {
      final notifications = [_recue('veille', DateTime(2026, 12, 25, 23, 59, 59))];

      expect(notifications.single.recueLe.isUtc, isTrue);
      expect(_rubriques(notifications, DateTime(2026, 12, 26)), ['Hier: veille 23:59']);
    });
  });
}
