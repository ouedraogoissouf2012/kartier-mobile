import '../../../trust_score/domain/entities/apercu_trust_score.dart';
import '../../domain/entities/pertinence_matching.dart';
import '../../domain/entities/service_offert.dart';
import 'pertinence_matching_model.dart';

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
  final ApercuTrustScore? prestataireTrustScore;
  final PertinenceMatching? pertinence;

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
    this.prestataireTrustScore,
    this.pertinence,
  });

  /// Décode `ServiceTrouveResponse` (GET /services/search) comme `ServiceOffertResponse`
  /// (POST /services), qui n'en a que les treize premiers champs.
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
      prestataireTrustScore: _trustScoreDuMatching(json['detailMatching']),
      pertinence: PertinenceMatchingModel.lireDans(json),
    );
  }

  /// Trust Score du prestataire lu dans `detailMatching.trustScore` (#13) : le même que celui
  /// de GET /prestataires/{id}/trust-score, calculé par le serveur en même temps que la
  /// recherche. La liste n'a donc besoin d'aucun appel par carte.
  ///
  /// - entier de 0 à 100 : score calculé ;
  /// - `null` (la clé est présente : le serveur écrit les nulls) : pas encore de score ;
  /// - détail ou clé absents, ou valeur incohérente : `null`, score inconnu. Le badge n'est
  ///   alors pas affiché : un score présenté comme un gage de confiance n'est jamais déduit
  ///   d'une réponse incohérente. Le résultat, lui, reste utilisable — le badge n'est qu'un
  ///   complément, il ne fait pas échouer la recherche.
  static ApercuTrustScore? _trustScoreDuMatching(Object? detailMatching) {
    if (detailMatching is! Map<String, dynamic> || !detailMatching.containsKey('trustScore')) {
      return null;
    }
    return switch (detailMatching['trustScore']) {
      null => const ApercuTrustScore.nonCalcule(),
      final int score when score >= 0 && score <= 100 => ApercuTrustScore.calcule(score),
      _ => null,
    };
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
      prestataireTrustScore: prestataireTrustScore,
      pertinence: pertinence,
    );
  }
}
