import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/notifications/data/datasources/notification_remote_datasource.dart';
import 'package:kartier_mobile/features/notifications/data/repositories/notification_repository_impl.dart';
import 'package:kartier_mobile/features/notifications/domain/entities/notification_recue.dart';

import '../../../helpers/fake_http_client_adapter.dart';
import '../fakes/reponses_backend_notifications.dart';

const _liste = '/notifications';
const _compteur = '/notifications/count';
const _toutLire = '/notifications/lire-toutes';

void main() {
  late FakeHttpClientAdapter adaptateur;
  late NotificationRepositoryImpl depot;

  setUp(() {
    adaptateur = FakeHttpClientAdapter();
    depot = NotificationRepositoryImpl(NotificationRemoteDatasource(dioDeTest(adaptateur)));
  });

  Map<String, dynamic> valide({String id = idNotification1}) =>
      notificationBackend(id: id, createdAt: '2026-12-26T09:30:00');

  /// Programme une liste dont le premier élément est [element], et la lit.
  Future<List<NotificationRecue>> lireAvec(Object? element) {
    adaptateur.repondre('GET', _liste, corps: [element, valide(id: idNotification2)]);
    return depot.getNotifications();
  }

  group('GET /notifications', () {
    test('liste décodée à l’identique, dans l’ordre du serveur ; dates sans fuseau lues en UTC',
        () async {
      adaptateur.repondre('GET', _liste, corps: [
        notificationBackend(
          id: idNotification1,
          titre: 'Devis accepté',
          message: 'Le client a accepté votre devis pour « Réparation de fuites ».',
          createdAt: '2026-12-26T09:30:00.123456',
        ),
        notificationBackend(
          id: idNotification2,
          titre: 'Paiement reçu',
          message: 'Votre paiement est en sécurité chez Kartier.',
          lue: true,
          createdAt: '2026-12-25T18:45:00',
        ),
      ]);

      final notifications = await depot.getNotifications();

      expect(adaptateur.requetes.single.method, 'GET');
      expect(adaptateur.requetes.single.path, _liste);
      expect(notifications, [
        NotificationRecue(
          id: idNotification1,
          titre: 'Devis accepté',
          message: 'Le client a accepté votre devis pour « Réparation de fuites ».',
          lue: false,
          recueLe: DateTime.utc(2026, 12, 26, 9, 30, 0, 123, 456),
        ),
        NotificationRecue(
          id: idNotification2,
          titre: 'Paiement reçu',
          message: 'Votre paiement est en sécurité chez Kartier.',
          lue: true,
          recueLe: DateTime.utc(2026, 12, 25, 18, 45),
        ),
      ]);
    });

    test('boîte vide : liste vide', () async {
      adaptateur.repondre('GET', _liste, corps: <Object>[]);

      expect(await depot.getNotifications(), isEmpty);
    });

    test('champ inconnu (ajout futur du serveur, un type par exemple) : ignoré', () async {
      final notifications = await lireAvec({...valide(), 'type': 'PAIEMENT'});

      expect(notifications.map((notification) => notification.id), [idNotification1, idNotification2]);
    });

    test('titre et message vides : acceptés tels quels (seul le type est exigé)', () async {
      final notifications = await lireAvec({...valide(), 'titre': '', 'message': ''});

      expect(notifications.first.titre, isEmpty);
      expect(notifications.first.message, isEmpty);
    });
  });

  group('GET /notifications : échecs typés, jamais une DioException ni le texte du serveur', () {
    test('hors ligne : NetworkFailure', () async {
      adaptateur.couperReseau('GET', _liste);

      await expectLater(depot.getNotifications(), throwsA(isA<NetworkFailure>()));
    });

    test('401 : UnauthorizedFailure', () async {
      adaptateur.repondre('GET', _liste, statut: 401, corps: {'status': 401, 'message': 'Non authentifié'});

      await expectLater(depot.getNotifications(), throwsA(isA<UnauthorizedFailure>()));
    });

    test('404 : NotFoundFailure', () async {
      adaptateur.repondre('GET', _liste, statut: 404, corps: {'status': 404, 'message': 'Introuvable'});

      await expectLater(depot.getNotifications(), throwsA(isA<NotFoundFailure>()));
    });

    test('500 : ServerFailure', () async {
      adaptateur.repondre('GET', _liste, statut: 500, corps: erreurInterneBackend);

      await expectLater(depot.getNotifications(), throwsA(isA<ServerFailure>()));
    });
  });

  group('GET /notifications : corps incohérent, ServerFailure (jamais une notification inventée)', () {
    final corpsInvalides = <String, Object? Function()>{
      'corps qui n’est pas une liste (page HTML d’un portail captif)': () => '<html>Wi-Fi</html>',
      'objet au lieu d’une liste': () => {'notifications': <Object>[]},
      'corps absent': () => null,
      'doublon d’identifiant': () => [valide(), valide()],
    };
    for (final MapEntry(key: nom, value: corps) in corpsInvalides.entries) {
      test(nom, () async {
        adaptateur.repondre('GET', _liste, corps: corps());

        await expectLater(depot.getNotifications(), throwsA(isA<ServerFailure>()));
      });
    }

    final elementsInvalides = <String, Object? Function()>{
      'élément qui n’est pas un objet': () => 'Devis accepté',
      'identifiant absent': () => Map.of(valide())..remove('id'),
      'identifiant vide': () => {...valide(), 'id': ''},
      'identifiant numérique': () => {...valide(), 'id': 42},
      'titre absent': () => Map.of(valide())..remove('titre'),
      'titre nul': () => {...valide(), 'titre': null},
      'message absent': () => Map.of(valide())..remove('message'),
      'message numérique': () => {...valide(), 'message': 3},
      '« lue » absent (jamais deviné)': () => Map.of(valide())..remove('lue'),
      '« lue » en texte': () => {...valide(), 'lue': 'true'},
      '« lue » nul': () => {...valide(), 'lue': null},
      'date absente': () => Map.of(valide())..remove('createdAt'),
      'date nulle': () => {...valide(), 'createdAt': null},
      'date mal formée': () => {...valide(), 'createdAt': '26/12/2026 09:30'},
      'date impossible (30 février)': () => {...valide(), 'createdAt': '2026-02-30T09:30:00'},
    };
    for (final MapEntry(key: nom, value: element) in elementsInvalides.entries) {
      test(nom, () async {
        await expectLater(lireAvec(element()), throwsA(isA<ServerFailure>()));
      });
    }
  });

  group('GET /notifications/count', () {
    test('nombre de non lues du serveur', () async {
      adaptateur.repondre('GET', _compteur, corps: compteurBackend(3));

      expect(await depot.getNombreNonLues(), 3);
      expect(adaptateur.requetes.single.path, _compteur);
    });

    test('zéro', () async {
      adaptateur.repondre('GET', _compteur, corps: compteurBackend(0));

      expect(await depot.getNombreNonLues(), 0);
    });

    test('hors ligne : NetworkFailure', () async {
      adaptateur.couperReseau('GET', _compteur);

      await expectLater(depot.getNombreNonLues(), throwsA(isA<NetworkFailure>()));
    });

    test('500 : ServerFailure', () async {
      adaptateur.repondre('GET', _compteur, statut: 500, corps: erreurInterneBackend);

      await expectLater(depot.getNombreNonLues(), throwsA(isA<ServerFailure>()));
    });

    final invalides = <String, Object?>{
      'objet vide': <String, Object?>{},
      'nombre négatif': {'nonLues': -1},
      'nombre décimal': {'nonLues': 2.5},
      'nombre en texte': {'nonLues': '3'},
      'nombre nul': {'nonLues': null},
      'nombre nu, hors objet': 3,
    };
    for (final MapEntry(key: nom, value: corps) in invalides.entries) {
      test('corps incohérent ($nom) : ServerFailure', () async {
        adaptateur.repondre('GET', _compteur, corps: corps);

        await expectLater(depot.getNombreNonLues(), throwsA(isA<ServerFailure>()));
      });
    }
  });

  group('PUT /notifications/lire-toutes', () {
    test('204 sans corps : réussi ; une seule requête PUT, sans corps envoyé', () async {
      adaptateur.repondreSansCorps('PUT', _toutLire);

      await depot.marquerToutesLues();

      final requete = adaptateur.requetes.single;
      expect(requete.method, 'PUT');
      expect(requete.path, _toutLire);
      expect(requete.data, isNull);
    });

    test('hors ligne : NetworkFailure', () async {
      adaptateur.couperReseau('PUT', _toutLire);

      await expectLater(depot.marquerToutesLues(), throwsA(isA<NetworkFailure>()));
    });

    test('500 : ServerFailure', () async {
      adaptateur.repondre('PUT', _toutLire, statut: 500, corps: erreurInterneBackend);

      await expectLater(depot.marquerToutesLues(), throwsA(isA<ServerFailure>()));
    });
  });
}
