import 'package:kartier_mobile/features/services/domain/entities/pertinence_matching.dart';
import 'package:kartier_mobile/features/services/domain/entities/service_offert.dart';

// Pertinences du domaine identiques aux corps de `reponses_backend_recherche.dart` (valeurs de
// `ServiceControllerTest.rechercheClassee`, kartier-backend #13).

/// Prestataire noté 85, à 1,25 km dans un rayon de 5 km, une demande en cours, deux
/// collaborations réussies avec le client : 70,8.
const pertinenceNote = PertinenceMatching(
  score: 70.8,
  rayonKm: 5,
  trustScore: 85,
  demandesEnCours: 1,
  collaborations: 2,
  mesures: [
    MesureCritereMatching(critere: CritereMatching.distance, poids: 35, valeur: 75),
    MesureCritereMatching(critere: CritereMatching.trustScore, poids: 25, valeur: 85),
    MesureCritereMatching(critere: CritereMatching.disponibilite, poids: 20, valeur: 50),
    MesureCritereMatching(critere: CritereMatching.historique, poids: 20, valeur: 66.7),
  ],
);

/// Nouveau prestataire (Trust Score non calculé : valeur neutre 50), à 500 m, libre, sans
/// historique avec le client : 64,0.
const pertinenceNouveau = PertinenceMatching(
  score: 64,
  rayonKm: 5,
  trustScore: null,
  demandesEnCours: 0,
  collaborations: 0,
  mesures: [
    MesureCritereMatching(critere: CritereMatching.distance, poids: 35, valeur: 90),
    MesureCritereMatching(critere: CritereMatching.trustScore, poids: 25, valeur: 50, neutre: true),
    MesureCritereMatching(critere: CritereMatching.disponibilite, poids: 20, valeur: 100),
    MesureCritereMatching(critere: CritereMatching.historique, poids: 20, valeur: 0),
  ],
);

/// Un résultat de recherche minimal, d'identifiant [id], avec [pertinence] (aucune par défaut).
ServiceOffert serviceTrouve(
  String id, {
  PertinenceMatching? pertinence,
  String prestataireNom = 'Yao Plomberie',
  String titre = 'Réparation de fuite',
  double? distanceKm = 1.25,
}) =>
    ServiceOffert(
      id: id,
      prestataireId: 'p-$id',
      prestataireNom: prestataireNom,
      categorie: CategorieService.plomberie,
      titre: titre,
      disponible: true,
      distanceKm: distanceKm,
      pertinence: pertinence,
    );
