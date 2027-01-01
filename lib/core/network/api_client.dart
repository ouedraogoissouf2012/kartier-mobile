import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:injectable/injectable.dart';

import '../configuration/configuration_serveur.dart';

@singleton
class ApiClient {
  late final Dio _dio;
  final FlutterSecureStorage _storage;

  /// [configuration] : adresse du serveur de cette compilation (#22), seule source de l'adresse de l'API.
  ApiClient(this._storage, {required ConfigurationServeur configuration}) {
    _dio = Dio(BaseOptions(
      baseUrl: configuration.urlApi.toString(),
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: {'Content-Type': 'application/json'},
    ));

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.read(key: 'kartier_token');
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          handler.next(error);
        },
      ),
    );
  }

  Dio get dio => _dio;
}
