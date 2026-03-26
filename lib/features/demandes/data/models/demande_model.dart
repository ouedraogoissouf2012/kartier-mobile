import '../../../services/domain/entities/service_offert.dart';
import '../../domain/entities/demande.dart';

class DemandeModel {
  final String id;
  final String clientId;
  final String? clientNom;
  final String? prestataireId;
  final String? prestataireNom;
  final String categorie;
  final String titre;
  final String? description;
  final String? adresse;
  final double? latitude;
  final double? longitude;
  final String statut;
  final String? createdAt;
  final String? updatedAt;

  const DemandeModel({
    required this.id,
    required this.clientId,
    this.clientNom,
    this.prestataireId,
    this.prestataireNom,
    required this.categorie,
    required this.titre,
    this.description,
    this.adresse,
    this.latitude,
    this.longitude,
    required this.statut,
    this.createdAt,
    this.updatedAt,
  });

  factory DemandeModel.fromJson(Map<String, dynamic> json) => DemandeModel(
    id:              json['id'] as String,
    clientId:        json['clientId'] as String,
    clientNom:       json['clientNom'] as String?,
    prestataireId:   json['prestataireId'] as String?,
    prestataireNom:  json['prestataireNom'] as String?,
    categorie:       json['categorie'] as String,
    titre:           json['titre'] as String,
    description:     json['description'] as String?,
    adresse:         json['adresse'] as String?,
    latitude:        (json['latitude'] as num?)?.toDouble(),
    longitude:       (json['longitude'] as num?)?.toDouble(),
    statut:          json['statut'] as String,
    createdAt:       json['createdAt'] as String?,
    updatedAt:       json['updatedAt'] as String?,
  );

  Demande toDomain() => Demande(
    id:             id,
    clientId:       clientId,
    clientNom:      clientNom,
    prestataireId:  prestataireId,
    prestataireNom: prestataireNom,
    categorie:      CategorieService.fromApi(categorie),
    titre:          titre,
    description:    description,
    adresse:        adresse,
    latitude:       latitude,
    longitude:      longitude,
    statut:         StatutDemande.fromApi(statut),
    createdAt:      createdAt != null ? DateTime.tryParse(createdAt!) : null,
    updatedAt:      updatedAt != null ? DateTime.tryParse(updatedAt!) : null,
  );
}
