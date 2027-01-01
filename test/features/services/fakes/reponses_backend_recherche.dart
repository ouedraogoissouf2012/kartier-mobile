// Corps de GET /api/v1/services/search calqués sur `ServiceTrouveResponse` (kartier-backend main
// 099bc9f, #13) : les valeurs sont celles de `ServiceControllerTest.rechercheClassee`, cohérentes
// avec la formule du score de matching (35 × distance + 25 × Trust Score + 20 × disponibilité
// + 20 × historique).
// - `detailMatching.trustScore` est le Trust Score du prestataire (0 à 100), identique à celui de
//   GET /prestataires/{id}/trust-score (`ComputeMatchingScoreService`, lignes 45-46) ; il vaut
//   `null` (clé présente : Jackson écrit les nulls) quand le score n'est pas calculé, et la
//   métrique TRUST_SCORE est alors NEUTRE à 50.
// - Jackson écrit les BigDecimal au dixième : 70.8, 75.0.

const idServiceNote = 'bbbbbbbb-0000-4000-8000-000000000001';
const idServiceNouveau = 'bbbbbbbb-0000-4000-8000-000000000002';
const idPrestataireYao = 'aaaaaaaa-0000-4000-8000-000000000011';
const idPrestataireNouveauVenu = 'aaaaaaaa-0000-4000-8000-000000000012';

Map<String, dynamic> _metrique(String code, int poids, double valeur, String statut) =>
    {'code': code, 'poids': poids, 'valeur': valeur, 'statut': statut};

/// Prestataire noté 85, à 1,25 km dans un rayon de 5 km, une demande en cours, deux
/// collaborations réussies avec le client : score de matching 70,8.
Map<String, dynamic> serviceTrouveNoteBackend() => {
      'id': idServiceNote,
      'prestataireId': idPrestataireYao,
      'prestataireNom': 'Yao Plomberie',
      'prestatairePhotoUrl': null,
      'prestataireLatitude': 5.36,
      'prestataireLongitude': -3.99,
      'categorie': 'PLOMBERIE',
      'titre': 'Réparation de fuite',
      'description': 'Intervention sous 24 h',
      'tarif': 15000,
      'disponible': true,
      'distanceKm': 1.25,
      'prestataireVerifie': true,
      'scoreMatching': 70.8,
      'detailMatching': {
        'rayonKm': 5.0,
        'trustScore': 85,
        'demandesEnCours': 1,
        'collaborations': 2,
        'metriques': [
          _metrique('DISTANCE', 35, 75.0, 'MESUREE'),
          _metrique('TRUST_SCORE', 25, 85.0, 'MESUREE'),
          _metrique('DISPONIBILITE', 20, 50.0, 'MESUREE'),
          _metrique('HISTORIQUE', 20, 66.7, 'MESUREE'),
        ],
      },
    };

/// Nouveau prestataire (Trust Score non calculé), à 500 m, libre, sans historique avec le
/// client : score de matching 64,0.
Map<String, dynamic> serviceTrouveNouveauBackend() => {
      'id': idServiceNouveau,
      'prestataireId': idPrestataireNouveauVenu,
      'prestataireNom': 'Ibrahim Diallo',
      'prestatairePhotoUrl': null,
      'prestataireLatitude': 5.35,
      'prestataireLongitude': -3.98,
      'categorie': 'ELECTRICITE',
      'titre': 'Installation de prises',
      'description': null,
      'tarif': null,
      'disponible': true,
      'distanceKm': 0.5,
      'prestataireVerifie': false,
      'scoreMatching': 64.0,
      'detailMatching': {
        'rayonKm': 5.0,
        'trustScore': null,
        'demandesEnCours': 0,
        'collaborations': 0,
        'metriques': [
          _metrique('DISTANCE', 35, 90.0, 'MESUREE'),
          _metrique('TRUST_SCORE', 25, 50.0, 'NEUTRE'),
          _metrique('DISPONIBILITE', 20, 100.0, 'MESUREE'),
          _metrique('HISTORIQUE', 20, 0.0, 'MESUREE'),
        ],
      },
    };

/// [serviceTrouveNoteBackend] dont `detailMatching.trustScore` vaut [trustScore] (n'importe
/// quelle valeur JSON, pour éprouver le décodage).
Map<String, dynamic> serviceTrouveAvecTrustScoreBackend(Object? trustScore) {
  final corps = serviceTrouveNoteBackend();
  final detail = corps['detailMatching'] as Map<String, dynamic>;
  return {
    ...corps,
    'detailMatching': {...detail, 'trustScore': trustScore},
  };
}

/// [serviceTrouveNoteBackend] sous un autre identifiant, avec son propre score et sa distance :
/// pour composer des listes dont l'ordre (celui du serveur) n'est ni celui des scores ni celui
/// des distances.
Map<String, dynamic> serviceTrouveBackend({
  required String id,
  required double scoreMatching,
  required double distanceKm,
  String titre = 'Réparation de fuite',
}) =>
    {...serviceTrouveNoteBackend(), 'id': id, 'scoreMatching': scoreMatching, 'distanceKm': distanceKm, 'titre': titre};

/// Corps de POST /api/v1/services (`ServiceOffertResponse`) : les treize champs d'un service,
/// sans score de matching ni détail.
Map<String, dynamic> serviceOffertBackend() => serviceTrouveNoteBackend()
  ..remove('scoreMatching')
  ..remove('detailMatching');
