// Corps de GET /api/v1/prestataires/{id}/trust-score calqués sur `TrustScoreResponse`
// (kartier-backend, main) : les valeurs sont celles que `CalculTrustScore` produit réellement.
// - Une métrique a une valeur si et seulement si elle est DISPONIBLE, des observations sauf
//   si elle est INDISPONIBLE (aucune source : seul TEMPS_REPONSE l'est aujourd'hui, #56).
// - VERIFICATION est toujours DISPONIBLE (un fait, une observation) : 100.0 ou 0.0.
// - Jackson écrit les BigDecimal au dixième : 80.0, 100.0.

const idPrestataireNote = 'aaaaaaaa-0000-4000-8000-000000000001';
const idPrestataireNouveau = 'aaaaaaaa-0000-4000-8000-000000000002';

Map<String, dynamic> metriqueBackend(
  String code,
  int poids,
  String statut, {
  num? valeur,
  int? observations,
}) =>
    {
      'code': code,
      'poids': poids,
      'statut': statut,
      'valeur': valeur,
      'observations': observations,
    };

/// Prestataire actif : 4 avis (somme 17, soit 81,3), 4 demandes terminées sur 5 clôturées,
/// 2 prestations sans litige (insuffisant). Couverture 70 %.
/// Score exact : 100 × (30 × 0,8125 + 25 × 0,8 + 15 × v) / 70, soit 85 vérifié, 63 sinon.
Map<String, dynamic> trustScoreCalculeBackend({
  String prestataireId = idPrestataireNote,
  bool verifie = true,
}) =>
    {
      'prestataireId': prestataireId,
      'statut': 'CALCULE',
      'score': verifie ? 85 : 63,
      'couverture': 70,
      'metriques': [
        metriqueBackend('NOTE', 30, 'DISPONIBLE', valeur: 81.3, observations: 4),
        metriqueBackend('COMPLETION', 25, 'DISPONIBLE', valeur: 80.0, observations: 5),
        metriqueBackend('TEMPS_REPONSE', 15, 'INDISPONIBLE'),
        metriqueBackend('VERIFICATION', 15, 'DISPONIBLE', valeur: verifie ? 100.0 : 0.0, observations: 1),
        metriqueBackend('LITIGES', 15, 'INSUFFISANT', observations: 2),
      ],
    };

/// Nouveau prestataire : aucune évaluation, aucune demande clôturée. Pas de score, couverture 0,
/// mais les observations et la vérification restent visibles.
Map<String, dynamic> trustScoreNonCalculeBackend({
  String prestataireId = idPrestataireNouveau,
  bool verifie = false,
}) =>
    {
      'prestataireId': prestataireId,
      'statut': 'NON_CALCULE',
      'score': null,
      'couverture': 0,
      'metriques': [
        metriqueBackend('NOTE', 30, 'INSUFFISANT', observations: 0),
        metriqueBackend('COMPLETION', 25, 'INSUFFISANT', observations: 1),
        metriqueBackend('TEMPS_REPONSE', 15, 'INDISPONIBLE'),
        metriqueBackend('VERIFICATION', 15, 'DISPONIBLE', valeur: verifie ? 100.0 : 0.0, observations: 1),
        metriqueBackend('LITIGES', 15, 'INSUFFISANT', observations: 0),
      ],
    };

/// Réponse 404 du backend (compte inconnu ou qui n'est pas prestataire).
const trustScoreIntrouvableBackend = <String, dynamic>{
  'status': 404,
  'message': 'Prestataire introuvable',
  'timestamp': '2026-12-25T10:00:00',
};
