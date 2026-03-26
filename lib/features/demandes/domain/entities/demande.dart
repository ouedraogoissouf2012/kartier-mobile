import '../../../services/domain/entities/service_offert.dart';

enum StatutDemande {
  ouverte,
  enCours,
  terminee,
  annulee;

  String get label => switch (this) {
    StatutDemande.ouverte   => 'Ouverte',
    StatutDemande.enCours   => 'En cours',
    StatutDemande.terminee  => 'Terminée',
    StatutDemande.annulee   => 'Annulée',
  };

  String get apiValue => switch (this) {
    StatutDemande.ouverte  => 'OUVERTE',
    StatutDemande.enCours  => 'EN_COURS',
    StatutDemande.terminee => 'TERMINEE',
    StatutDemande.annulee  => 'ANNULEE',
  };

  static StatutDemande fromApi(String value) => switch (value) {
    'OUVERTE'   => StatutDemande.ouverte,
    'EN_COURS'  => StatutDemande.enCours,
    'TERMINEE'  => StatutDemande.terminee,
    'ANNULEE'   => StatutDemande.annulee,
    _           => StatutDemande.ouverte,
  };
}

class Demande {
  final String id;
  final String clientId;
  final String? clientNom;
  final String? prestataireId;
  final String? prestataireNom;
  final CategorieService categorie;
  final String titre;
  final String? description;
  final String? adresse;
  final double? latitude;
  final double? longitude;
  final StatutDemande statut;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Demande({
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
}
