import '../../../../core/hors_ligne/lecteur_avec_cache.dart';
import '../../../../core/hors_ligne/lecture.dart';
import '../../../services/domain/entities/service_offert.dart';
import '../../domain/entities/demande.dart';
import '../../domain/repositories/demande_repository.dart';
import '../datasources/demande_remote_datasource.dart';
import '../models/demande_model.dart';

class DemandeRepositoryImpl implements DemandeRepository {
  final DemandeRemoteDatasource _remote;
  final LecteurAvecCache _lecteur;

  const DemandeRepositoryImpl(this._remote, {required LecteurAvecCache lecteur}) : _lecteur = lecteur;

  /// Clés des copies locales (#15) : noms logiques, sans donnée personnelle.
  static const cleMesDemandes = 'demandes.mes';
  static const cleDemandesRecues = 'demandes.recues';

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
  Future<Lecture<List<Demande>>> getMesDemandes() =>
      _lecteur.lire(cle: cleMesDemandes, serveur: _remote.getMesDemandes, decoder: _demandes);

  @override
  Future<Lecture<List<Demande>>> getDemandesRecues() =>
      _lecteur.lire(cle: cleDemandesRecues, serveur: _remote.getDemandesRecues, decoder: _demandes);

  static List<Demande> _demandes(Object? json) =>
      [for (final e in json as List) DemandeModel.fromJson(e as Map<String, dynamic>).toDomain()];

  @override
  Future<Demande> updateStatut({
    required String demandeId,
    required StatutDemande statut,
  }) async {
    final model = await _remote.updateStatut(demandeId: demandeId, statut: statut);
    return model.toDomain();
  }
}
