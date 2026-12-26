import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/network/failure_depuis_dio.dart';

import '../../helpers/erreurs_reseau.dart';

DioException _erreurDeType(DioExceptionType type) =>
    DioException(requestOptions: RequestOptions(path: '/x'), type: type);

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

    for (final statut in [400, 403, 409, 410, 500, 503]) {
      test('$statut : ServerFailure qui garde le statut, jamais une absence de réseau', () {
        final echec = failureDepuisDio(erreurHttp(statut));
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
