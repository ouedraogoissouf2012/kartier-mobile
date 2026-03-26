import '../entities/service_offert.dart';
import '../repositories/service_repository.dart';

class SearchServicesUseCase {
  final ServiceRepository _repository;

  const SearchServicesUseCase(this._repository);

  Future<List<ServiceOffert>> execute({
    required double latitude,
    required double longitude,
    double rayonKm = 5.0,
    CategorieService? categorie,
  }) {
    return _repository.searchNearby(
      latitude: latitude,
      longitude: longitude,
      rayonKm: rayonKm,
      categorie: categorie,
    );
  }
}
