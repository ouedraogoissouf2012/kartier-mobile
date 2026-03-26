import 'package:dio/dio.dart';
import '../../../services/domain/entities/service_offert.dart';
import '../../domain/entities/demande.dart';
import '../models/demande_model.dart';

class DemandeRemoteDatasource {
  final Dio _dio;

  const DemandeRemoteDatasource(this._dio);

  Future<DemandeModel> createDemande({
    String? prestataireId,
    required CategorieService categorie,
    required String titre,
    String? description,
    String? adresse,
    double? latitude,
    double? longitude,
  }) async {
    final body = <String, dynamic>{
      'categorie':  categorie.apiValue,
      'titre':      titre,
      if (prestataireId != null) 'prestataireId': prestataireId,
      if (description != null)   'description':   description,
      if (adresse != null)       'adresse':        adresse,
      if (latitude != null)      'latitude':       latitude,
      if (longitude != null)     'longitude':      longitude,
    };
    final response = await _dio.post('/demandes', data: body);
    return DemandeModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<List<DemandeModel>> getMesDemandes() async {
    final response = await _dio.get('/demandes/mes-demandes');
    return (response.data as List)
        .map((e) => DemandeModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<DemandeModel>> getDemandesRecues() async {
    final response = await _dio.get('/demandes/recues');
    return (response.data as List)
        .map((e) => DemandeModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<DemandeModel> updateStatut({
    required String demandeId,
    required StatutDemande statut,
  }) async {
    final response = await _dio.put(
      '/demandes/$demandeId/statut',
      data: {'statut': statut.apiValue},
    );
    return DemandeModel.fromJson(response.data as Map<String, dynamic>);
  }
}
