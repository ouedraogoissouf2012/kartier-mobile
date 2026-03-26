import 'package:dio/dio.dart';
import '../models/service_offert_model.dart';
import '../../domain/entities/service_offert.dart';

class ServiceRemoteDatasource {
  final Dio _dio;

  const ServiceRemoteDatasource(this._dio);

  Future<List<ServiceOffertModel>> searchNearby({
    required double latitude,
    required double longitude,
    required double rayonKm,
    CategorieService? categorie,
  }) async {
    final params = <String, dynamic>{
      'lat': latitude,
      'lon': longitude,
      'rayon': rayonKm,
      if (categorie != null) 'categorie': categorie.apiValue,
    };

    final response = await _dio.get(
      '/services/search',
      queryParameters: params,
    );

    final list = response.data as List<dynamic>;
    return list
        .map((e) => ServiceOffertModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ServiceOffertModel> createService({
    required CategorieService categorie,
    required String titre,
    String? description,
    double? tarif,
  }) async {
    final response = await _dio.post('/services', data: {
      'categorie': categorie.apiValue,
      'titre': titre,
      if (description != null) 'description': description,
      if (tarif != null) 'tarif': tarif,
    });
    return ServiceOffertModel.fromJson(response.data as Map<String, dynamic>);
  }
}
