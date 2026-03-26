import '../../../services/domain/entities/service_offert.dart';

class PrestataireStats {
  final int totalDemandes;
  final int demandesAcceptees;
  final int demandesTerminees;
  final int demandesRefusees;
  final int tauxAcceptation;

  const PrestataireStats({
    required this.totalDemandes,
    required this.demandesAcceptees,
    required this.demandesTerminees,
    required this.demandesRefusees,
    required this.tauxAcceptation,
  });
}

class Evaluation {
  final String id;
  final String evaluateurNom;
  final int note;
  final String? commentaire;
  final DateTime createdAt;

  const Evaluation({
    required this.id,
    required this.evaluateurNom,
    required this.note,
    this.commentaire,
    required this.createdAt,
  });
}

class PrestataireProfile {
  final String id;
  final String nom;
  final String email;
  final String? telephone;
  final String? photoUrl;
  final String? quartierNom;
  final double? noteMoyenne;
  final int nbEvaluations;
  final List<ServiceOffert> services;
  final List<Evaluation> evaluations;

  const PrestataireProfile({
    required this.id,
    required this.nom,
    required this.email,
    this.telephone,
    this.photoUrl,
    this.quartierNom,
    this.noteMoyenne,
    required this.nbEvaluations,
    required this.services,
    required this.evaluations,
  });

  String get noteMoyenneLabel {
    if (noteMoyenne == null || nbEvaluations == 0) return 'Pas encore noté';
    return '${noteMoyenne!.toStringAsFixed(1)} / 5 ($nbEvaluations avis)';
  }
}
