import '../../../../core/hors_ligne/lecture.dart';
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

  /// Mes demandes (client). Serveur indisponible : la dernière copie enregistrée sur l'appareil,
  /// avec sa date (#15) ; sans copie, l'échec (`Failure`).
  Future<Lecture<List<Demande>>> getMesDemandes();

  /// Demandes reçues (prestataire). Même repli hors ligne que [getMesDemandes].
  Future<Lecture<List<Demande>>> getDemandesRecues();

  Future<Demande> updateStatut({
    required String demandeId,
    required StatutDemande statut,
  });
}
