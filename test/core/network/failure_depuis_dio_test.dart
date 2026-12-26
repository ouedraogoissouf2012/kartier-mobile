import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/network/failure_depuis_dio.dart';

import '../../helpers/erreurs_reseau.dart';

DioException _erreurDeType(DioExceptionType type) =>
    DioException(requestOptions: RequestOptions(path: '/x'), type: type);

/// Corps d'erreur du backend (`ErrorResponse` : `status`, `message`, `timestamp`), tel que Dio le décode.
Map<String, Object?> _erreurBackend(int statut, String message) =>
    {'status': statut, 'message': message, 'timestamp': '2026-12-26T10:15:30.123456'};

void main() {
  group('failureDepuisDio', () {
    test('absence de réseau (forme exacte de l’adaptateur IO) : NetworkFailure', () {
      expect(failureDepuisDio(erreurHorsLigne()), isA<NetworkFailure>());
    });

    for (final type in [
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
    ]) {
      test('délai dépassé ($type) : NetworkFailure', () {
        expect(failureDepuisDio(_erreurDeType(type)), isA<NetworkFailure>());
      });
    }

    test('401 : UnauthorizedFailure', () {
      expect(failureDepuisDio(erreurHttp(401)), isA<UnauthorizedFailure>());
    });

    test('404 : NotFoundFailure', () {
      expect(failureDepuisDio(erreurHttp(404)), isA<NotFoundFailure>());
    });

    test('403 : ForbiddenFailure (accès refusé, réessayer ne changerait rien)', () {
      expect(failureDepuisDio(erreurHttp(403, corps: _erreurBackend(403, 'Vous ne participez pas à cette demande'))),
          const ForbiddenFailure());
    });

    group('409 : ConflictFailure, avec le motif rédigé par le serveur pour l’utilisateur', () {
      test('motif lu dans l’ErrorResponse du backend', () {
        final echec = failureDepuisDio(erreurHttp(409, corps: _erreurBackend(409, 'Vous avez déjà évalué cette demande')));

        expect(echec, isA<ConflictFailure>().having((e) => e.motif, 'motif', 'Vous avez déjà évalué cette demande'));
        expect(echec.message, 'Vous avez déjà évalué cette demande');
      });

      test('motif débarrassé de ses espaces de bord', () {
        final echec = failureDepuisDio(erreurHttp(409, corps: _erreurBackend(409, '  Délai écoulé \n')));

        expect(echec, isA<ConflictFailure>().having((e) => e.motif, 'motif', 'Délai écoulé'));
      });

      for (final (cas, corps) in <(String, Object?)>[
        ('sans corps', null),
        ('corps non JSON (page d’un proxy)', '<html>409 Conflict</html>'),
        ('message absent', {'status': 409}),
        ('message vide', _erreurBackend(409, '   ')),
        ('message qui n’est pas un texte', {'status': 409, 'message': 42}),
        ('liste au lieu d’un objet', ['Vous avez déjà évalué cette demande']),
      ]) {
        test('$cas : pas de motif, jamais le corps brut', () {
          final echec = failureDepuisDio(erreurHttp(409, corps: corps));

          expect(echec, isA<ConflictFailure>().having((e) => e.motif, 'motif', isNull));
          expect(echec.message, 'Réponse HTTP 409');
        });
      }
    });

    group('400 : ValidationFailure, avec le motif du serveur', () {
      test('motif lu dans l’ErrorResponse du backend', () {
        final echec = failureDepuisDio(
          erreurHttp(400, corps: _erreurBackend(400, 'La note doit être comprise entre 1 et 5')),
        );

        expect(echec, isA<ValidationFailure>().having((e) => e.motif, 'motif', 'La note doit être comprise entre 1 et 5'));
        expect(echec.message, 'La note doit être comprise entre 1 et 5');
      });

      test('sans motif lisible : pas de motif', () {
        final echec = failureDepuisDio(erreurHttp(400, corps: 'Bad Request'));

        expect(echec, isA<ValidationFailure>().having((e) => e.motif, 'motif', isNull));
        expect(echec.message, 'Réponse HTTP 400');
      });
    });

    group('413 : PayloadTooLargeFailure, avec le motif du serveur', () {
      test('motif lu dans l’ErrorResponse du backend', () {
        final echec = failureDepuisDio(
          erreurHttp(413, corps: _erreurBackend(413, 'Le document dépasse la taille maximale de 5 Mo')),
        );

        expect(
          echec,
          isA<PayloadTooLargeFailure>().having((e) => e.motif, 'motif', 'Le document dépasse la taille maximale de 5 Mo'),
        );
        expect(echec.message, 'Le document dépasse la taille maximale de 5 Mo');
      });

      test('sans motif lisible (page d’un proxy frontal) : pas de motif, le statut seul', () {
        final echec = failureDepuisDio(erreurHttp(413, corps: '<html>413 Request Entity Too Large</html>'));

        expect(echec, isA<PayloadTooLargeFailure>().having((e) => e.motif, 'motif', isNull));
        expect(echec.message, 'Réponse HTTP 413');
      });
    });

    group('415 : UnsupportedMediaTypeFailure, avec le motif du serveur', () {
      test('motif lu dans l’ErrorResponse du backend', () {
        final echec = failureDepuisDio(erreurHttp(
          415,
          corps: _erreurBackend(415, 'Type de contenu non pris en charge : attendu multipart/form-data'),
        ));

        expect(
          echec,
          isA<UnsupportedMediaTypeFailure>()
              .having((e) => e.motif, 'motif', 'Type de contenu non pris en charge : attendu multipart/form-data'),
        );
      });

      test('sans motif lisible : pas de motif, le statut seul', () {
        final echec = failureDepuisDio(erreurHttp(415));

        expect(echec, isA<UnsupportedMediaTypeFailure>().having((e) => e.motif, 'motif', isNull));
        expect(echec.message, 'Réponse HTTP 415');
      });
    });

    test('égalité : même type et même motif', () {
      expect(const ConflictFailure('Délai écoulé'), const ConflictFailure('Délai écoulé'));
      expect(const ConflictFailure('Délai écoulé'), isNot(const ConflictFailure()));
      expect(const ValidationFailure('Note invalide'), isNot(const ConflictFailure('Note invalide')));
      expect(const PayloadTooLargeFailure('Trop lourd'), const PayloadTooLargeFailure('Trop lourd'));
      expect(const PayloadTooLargeFailure('Refus'), isNot(const UnsupportedMediaTypeFailure('Refus')));
      expect(const UnsupportedMediaTypeFailure('Refus'), isNot(const ValidationFailure('Refus')));
    });

    for (final statut in [410, 500, 503]) {
      test('$statut : ServerFailure qui garde le statut, jamais une absence de réseau', () {
        final echec = failureDepuisDio(erreurHttp(statut, corps: _erreurBackend(statut, 'Une erreur interne est survenue')));
        expect(echec, isA<ServerFailure>());
        expect(echec.message, contains('$statut'));
      });
    }

    for (final type in [
      DioExceptionType.cancel,
      DioExceptionType.badCertificate,
      DioExceptionType.unknown,
    ]) {
      test('$type : ServerFailure (ni réseau, ni introuvable)', () {
        expect(failureDepuisDio(_erreurDeType(type)), isA<ServerFailure>());
      });
    }
  });
}
