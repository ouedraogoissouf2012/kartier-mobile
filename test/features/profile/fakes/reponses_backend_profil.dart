// Corps calqués sur les DTO du backend (kartier-backend, main) :
// - `PrestataireProfileResponse` (GET /api/v1/users/{id}/profile et GET /api/v1/users/me).
//   Les évaluations, la moyenne et leur nombre n'incluent que les avis RÉVÉLÉS par la revue
//   en double aveugle (`GetPrestataireProfileService`, backend #7/#59).
//   `quartierNom` vaut « nom, ville » ; `tarif` est un BigDecimal (15000.00 → 15000.0).
// - `PrestataireStatsResponse` (GET /api/v1/users/me/stats).

const idPrestataireProfil = 'aaaaaaaa-0000-4000-8000-000000000001';

/// Prestataire actif : deux services (dont un indisponible et sans tarif), quatre avis
/// révélés (5, 4, 4, 4 : moyenne 4,25).
Map<String, dynamic> profilPrestataireBackend({
  String id = idPrestataireProfil,
  String nom = 'Awa Koné',
  String? photoUrl,
}) =>
    {
      'id': id,
      'nom': nom,
      'email': 'awa@example.com',
      'telephone': '0700000000',
      'photoUrl': photoUrl,
      'quartierNom': 'Cocody, Abidjan',
      'noteMoyenne': 4.25,
      'nbEvaluations': 4,
      'services': [
        {
          'id': 'svc-1',
          'categorie': 'PLOMBERIE',
          'titre': 'Réparation de fuites',
          'description': 'Robinets, chasses d’eau, canalisations.',
          'tarif': 15000.0,
          'disponible': true,
        },
        {
          'id': 'svc-2',
          'categorie': 'COURS_PARTICULIERS',
          'titre': 'Soutien scolaire en maths',
          'description': null,
          'tarif': null,
          'disponible': false,
        },
      ],
      'evaluations': [
        {
          'id': 'ev-1',
          'evaluateurNom': 'Yao Kouassi',
          'note': 5,
          'commentaire': 'Travail soigné, ponctuelle.',
          'createdAt': '2026-12-20T14:30:00',
        },
        {
          'id': 'ev-2',
          'evaluateurNom': 'Marie Bamba',
          'note': 4,
          'commentaire': null,
          'createdAt': '2026-12-18T09:05:12.345678',
        },
        {
          'id': 'ev-3',
          'evaluateurNom': 'Koffi Yao',
          'note': 4,
          'commentaire': 'Bon travail.',
          'createdAt': '2026-12-10T08:00:00',
        },
        {
          'id': 'ev-4',
          'evaluateurNom': 'Fatou Traoré',
          'note': 4,
          'commentaire': 'Rapide et efficace.',
          'createdAt': '2026-12-02T17:45:00',
        },
      ],
    };

/// Nouveau prestataire : ni service, ni avis révélé (la moyenne est alors nulle), ni quartier.
Map<String, dynamic> profilNouveauBackend({String id = 'aaaaaaaa-0000-4000-8000-000000000002'}) => {
      'id': id,
      'nom': 'Ibrahim Diallo',
      'email': 'ibrahim@example.com',
      'telephone': null,
      'photoUrl': null,
      'quartierNom': null,
      'noteMoyenne': null,
      'nbEvaluations': 0,
      'services': <Object>[],
      'evaluations': <Object>[],
    };

const statsBackend = <String, dynamic>{
  'totalDemandes': 12,
  'demandesAcceptees': 3,
  'demandesTerminees': 7,
  'demandesRefusees': 2,
  'tauxAcceptation': 83,
};

/// Réponse 500 du backend : un identifiant inconnu lève aujourd'hui une RuntimeException
/// (`GetPrestataireProfileService`), traduite en 500 et non en 404.
const erreurInterneBackend = <String, dynamic>{
  'status': 500,
  'message': 'Une erreur interne est survenue',
  'timestamp': '2026-12-25T10:00:00',
};
