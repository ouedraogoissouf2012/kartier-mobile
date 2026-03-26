import '../../../services/domain/entities/service_offert.dart';
import '../entities/demande.dart';

abstract class DemandeRepository {
  Future<Demande> createDemande({
    String? prestataireId,
    required CategorieService categorie,
    required String titre,
    String? description,
    String? adresse,
    double? latitude,
    double? longitude,
  });

  Future<List<Demande>> getMesDemandes();

  Future<List<Demande>> getDemandesRecues();

  Future<Demande> updateStatut({
    required String demandeId,
    required StatutDemande statut,
  });
}
