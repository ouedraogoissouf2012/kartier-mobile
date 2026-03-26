import '../../domain/entities/service_offert.dart';

class ServiceOffertModel {
  final String id;
  final String prestataireId;
  final String prestataireNom;
  final String? prestatairePhotoUrl;
  final double? prestataireLatitude;
  final double? prestataireLongitude;
  final String categorie;
  final String titre;
  final String? description;
  final double? tarif;
  final bool disponible;
  final double? distanceKm;
  final bool prestataireVerifie;

  const ServiceOffertModel({
    required this.id,
    required this.prestataireId,
    required this.prestataireNom,
    this.prestatairePhotoUrl,
    this.prestataireLatitude,
    this.prestataireLongitude,
    required this.categorie,
    required this.titre,
    this.description,
    this.tarif,
    required this.disponible,
    this.distanceKm,
    this.prestataireVerifie = false,
  });

  factory ServiceOffertModel.fromJson(Map<String, dynamic> json) {
    return ServiceOffertModel(
      id: json['id'] as String,
      prestataireId: json['prestataireId'] as String,
      prestataireNom: json['prestataireNom'] as String? ?? '',
      prestatairePhotoUrl: json['prestatairePhotoUrl'] as String?,
      prestataireLatitude: (json['prestataireLatitude'] as num?)?.toDouble(),
      prestataireLongitude: (json['prestataireLongitude'] as num?)?.toDouble(),
      categorie: json['categorie'] as String,
      titre: json['titre'] as String,
      description: json['description'] as String?,
      tarif: (json['tarif'] as num?)?.toDouble(),
      disponible: json['disponible'] as bool? ?? true,
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
      prestataireVerifie: json['prestataireVerifie'] as bool? ?? false,
    );
  }

  ServiceOffert toDomain() {
    return ServiceOffert(
      id: id,
      prestataireId: prestataireId,
      prestataireNom: prestataireNom,
      prestatairePhotoUrl: prestatairePhotoUrl,
      prestataireLatitude: prestataireLatitude,
      prestataireLongitude: prestataireLongitude,
      categorie: CategorieService.fromApi(categorie),
      titre: titre,
      description: description,
      tarif: tarif,
      disponible: disponible,
      distanceKm: distanceKm,
      prestataireVerifie: prestataireVerifie,
    );
  }
}
