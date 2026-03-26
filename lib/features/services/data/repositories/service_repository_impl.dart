import '../../domain/entities/service_offert.dart';
import '../../domain/repositories/service_repository.dart';
import '../datasources/service_remote_datasource.dart';

class ServiceRepositoryImpl implements ServiceRepository {
  final ServiceRemoteDatasource _remote;

  const ServiceRepositoryImpl(this._remote);

  @override
  Future<List<ServiceOffert>> searchNearby({
    required double latitude,
    required double longitude,
    double rayonKm = 5.0,
    CategorieService? categorie,
  }) async {
    final models = await _remote.searchNearby(
      latitude: latitude,
      longitude: longitude,
      rayonKm: rayonKm,
      categorie: categorie,
    );
    return models.map((m) => m.toDomain()).toList();
  }

  @override
  Future<ServiceOffert> createService({
    required CategorieService categorie,
    required String titre,
    String? description,
    double? tarif,
  }) async {
    final model = await _remote.createService(
      categorie: categorie,
      titre: titre,
      description: description,
      tarif: tarif,
    );
    return model.toDomain();
  }
}
