import '../../../services/domain/entities/service_offert.dart';
import '../../domain/entities/demande.dart';
import '../../domain/repositories/demande_repository.dart';
import '../datasources/demande_remote_datasource.dart';

class DemandeRepositoryImpl implements DemandeRepository {
  final DemandeRemoteDatasource _remote;

  const DemandeRepositoryImpl(this._remote);

  @override
  Future<Demande> createDemande({
    String? prestataireId,
    required CategorieService categorie,
    required String titre,
    String? description,
    String? adresse,
    double? latitude,
    double? longitude,
  }) async {
    final model = await _remote.createDemande(
      prestataireId: prestataireId,
      categorie:     categorie,
      titre:         titre,
      description:   description,
      adresse:       adresse,
      latitude:      latitude,
      longitude:     longitude,
    );
    return model.toDomain();
  }

  @override
  Future<List<Demande>> getMesDemandes() async {
    final models = await _remote.getMesDemandes();
    return models.map((m) => m.toDomain()).toList();
  }

  @override
  Future<List<Demande>> getDemandesRecues() async {
    final models = await _remote.getDemandesRecues();
    return models.map((m) => m.toDomain()).toList();
  }

  @override
  Future<Demande> updateStatut({
    required String demandeId,
    required StatutDemande statut,
  }) async {
    final model = await _remote.updateStatut(demandeId: demandeId, statut: statut);
    return model.toDomain();
  }
}
