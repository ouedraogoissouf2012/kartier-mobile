import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/echec_envoi.dart';
import 'package:kartier_mobile/core/network/echec_envoi_depuis_dio.dart';

import '../../helpers/erreurs_reseau.dart';

DioException _erreurDeType(DioExceptionType type) =>
    DioException(requestOptions: RequestOptions(path: '/chat/messages'), type: type);

void main() {
  group('non parvenu au serveur : le renvoyer ne peut pas créer de doublon', () {
    test('connexion impossible (forme exacte de l’adaptateur IO, avant tout octet envoyé)', () {
      expect(echecEnvoiDepuisDio(erreurHorsLigne()), const EnvoiNonParvenu());
    });

    test('délai de connexion dépassé (connexion TCP jamais établie)', () {
      expect(echecEnvoiDepuisDio(_erreurDeType(DioExceptionType.connectionTimeout)), const EnvoiNonParvenu());
    });

    for (final statut in [408, 429]) {
      test('$statut : le serveur dit ne pas l’avoir traité', () {
        expect(echecEnvoiDepuisDio(erreurHttp(statut)), const EnvoiNonParvenu());
      });
    }
  });

  group('incertain : le serveur l’a peut-être enregistré', () {
    for (final type in [
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
      DioExceptionType.unknown,
      DioExceptionType.cancel,
      DioExceptionType.badCertificate,
    ]) {
      test('$type (requête au moins partiellement partie)', () {
        expect(echecEnvoiDepuisDio(_erreurDeType(type)), const EnvoiIncertain());
      });
    }

    for (final statut in [500, 502, 503, 504]) {
      test('$statut : l’erreur peut suivre l’enregistrement (diffusion temps réel, proxy)', () {
        expect(echecEnvoiDepuisDio(erreurHttp(statut)), const EnvoiIncertain());
      });
    }
  });

  group('refusé : définitif, ne pas renvoyer tel quel', () {
    test('403 avec ErrorResponse : refus motivé par le message du serveur', () {
      final echec = echecEnvoiDepuisDio(erreurHttp(403, corps: {
        'status': 403,
        'message': 'Accès refusé à cette conversation',
      }));

      expect(echec, const EnvoiRefuse(statut: 403, motif: 'Accès refusé à cette conversation'));
    });

    for (final statut in [400, 404, 413]) {
      test('$statut sans corps lisible : refus sans motif (jamais le corps brut)', () {
        expect(echecEnvoiDepuisDio(erreurHttp(statut, corps: '<html>erreur</html>')), EnvoiRefuse(statut: statut));
      });
    }

    test('message vide ou blanc : pas de motif', () {
      expect(echecEnvoiDepuisDio(erreurHttp(400, corps: {'message': '   '})), const EnvoiRefuse(statut: 400));
    });
  });

  test('401 : session refusée (le jeton n’est plus valide)', () {
    expect(echecEnvoiDepuisDio(erreurHttp(401)), const EnvoiSessionRefusee());
  });

  test('égalité par valeur : deux refus de même statut et motif sont égaux', () {
    expect(const EnvoiRefuse(statut: 400, motif: 'x'), const EnvoiRefuse(statut: 400, motif: 'x'));
    expect(const EnvoiRefuse(statut: 400, motif: 'x'), isNot(const EnvoiRefuse(statut: 403, motif: 'x')));
    expect(const EnvoiRefuse(statut: 400, motif: 'x'), isNot(const EnvoiRefuse(statut: 400)));
  });
}
