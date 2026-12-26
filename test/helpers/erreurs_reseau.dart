import 'dart:io';

import 'package:dio/dio.dart';

// Erreurs telles que les repositories les propagent aujourd'hui : des DioException
// brutes, non converties en Failure (conversion prévue par #30). Les doubles des
// tests de cubits lèvent ces mêmes objets pour rester fidèles au code réel.

/// Réponse HTTP d'erreur (`validateStatus` de Dio refuse tout statut hors 2xx), avec le [corps]
/// déjà décodé par Dio (un `ErrorResponse` du backend : `{status, message, timestamp}`) s'il y en a un.
DioException erreurHttp(int statut, {String chemin = '/', Object? corps}) {
  final options = RequestOptions(path: chemin);
  return DioException.badResponse(
    statusCode: statut,
    requestOptions: options,
    response: Response<dynamic>(requestOptions: options, statusCode: statut, data: corps),
  );
}

/// Absence de réseau, sous la forme exacte produite par l'adaptateur IO de Dio
/// lorsqu'une SocketException survient.
DioException erreurHorsLigne([RequestOptions? options]) => DioException.connectionError(
      requestOptions: options ?? RequestOptions(),
      reason: 'Failed host lookup',
      error: const SocketException('Failed host lookup'),
    );
