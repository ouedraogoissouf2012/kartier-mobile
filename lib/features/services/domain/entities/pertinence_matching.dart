import 'package:equatable/equatable.dart';

/// Les critères du score de matching (kartier-backend #13, `MetriqueMatching`), dans l'ordre de
/// la formule du serveur : 35 × distance + 25 × Trust Score + 20 × disponibilité + 20 × historique
/// avec le client qui cherche.
enum CritereMatching {
  /// Proximité du prestataire : 100 au point de recherche, 0 au bord du rayon.
  distance,

  /// Trust Score du prestataire ; valeur neutre (50) tant qu'il n'est pas calculé.
  trustScore,

  /// Charge du prestataire : 100 sans demande en cours, moins à mesure qu'il en a.
  disponibilite,

  /// Prestations réussies entre le client qui cherche et ce prestataire.
  historique,
}

/// Ce qu'un critère a pesé dans la pertinence d'un résultat, tel que le serveur l'a mesuré.
class MesureCritereMatching extends Equatable {
  const MesureCritereMatching({
    required this.critere,
    required this.poids,
    required this.valeur,
    this.neutre = false,
  });

  /// `null` : critère ajouté au serveur depuis cette version de l'application. Il compte dans la
  /// pertinence comme les autres ; l'écran le présente sans pouvoir le nommer.
  final CritereMatching? critere;

  /// Poids du critère dans la pertinence, en points sur 100.
  final int poids;

  /// Valeur normalisée, de 0 à 100 (100 = le plus favorable).
  final double valeur;

  /// Valeur neutre, faute de mesure (Trust Score pas encore calculé : 50), ni bonne ni mauvaise.
  final bool neutre;

  /// Points apportés à la pertinence : poids × valeur / 100. C'est la lecture du détail publié par
  /// le serveur, pas un recalcul du score : le score affiché reste toujours le sien.
  double get points => poids * valeur / 100;

  @override
  List<Object?> get props => [critere, poids, valeur, neutre];
}

/// Pertinence d'un résultat de recherche (score de matching, kartier-backend #13) et ce qui
/// l'explique. Le serveur la calcule et classe les résultats par pertinence décroissante :
/// l'application la présente, elle ne la recalcule ni ne reclasse jamais.
class PertinenceMatching extends Equatable {
  const PertinenceMatching({
    required this.score,
    required this.rayonKm,
    required this.trustScore,
    required this.demandesEnCours,
    required this.collaborations,
    required this.mesures,
  });

  /// De 0 à 100, au dixième : c'est lui qui ordonne les résultats.
  final double score;

  /// Rayon effectif de la recherche, en kilomètres : la proximité est relative à lui.
  final double rayonKm;

  /// Trust Score du prestataire (0 à 100) ; `null` tant qu'il n'est pas calculé, faute d'historique.
  final int? trustScore;

  /// Demandes du prestataire en cours, tous clients confondus.
  final int demandesEnCours;

  /// Prestations réussies entre le client qui cherche et ce prestataire (hors celles qu'il a
  /// notées 1 ou 2).
  final int collaborations;

  /// Le détail de chaque critère, dans l'ordre où le serveur les donne (celui de la formule).
  final List<MesureCritereMatching> mesures;

  @override
  List<Object?> get props => [score, rayonKm, trustScore, demandesEnCours, collaborations, mesures];
}
