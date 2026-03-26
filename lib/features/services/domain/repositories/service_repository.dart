import '../entities/service_offert.dart';

abstract class ServiceRepository {
  Future<List<ServiceOffert>> searchNearby({
    required double latitude,
    required double longitude,
    double rayonKm = 5.0,
    CategorieService? categorie,
  });

  Future<ServiceOffert> createService({
    required CategorieService categorie,
    required String titre,
    String? description,
    double? tarif,
  });
}
