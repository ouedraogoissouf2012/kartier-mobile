// Corps de réponse reproduisant le contrat du backend (branche main), pour que
// les tests des couches data vérifient le décodage contre le vrai format.

/// AuthResponse (POST /api/v1/auth/login et /auth/register).
Map<String, dynamic> authResponseBackend({String role = 'PRESTATAIRE'}) => {
      'token': 'jeton-serveur',
      'userId': '6f1c2a9e-0000-4000-8000-000000000001',
      'nom': 'Awa Koné',
      'email': 'awa@example.com',
      'role': role,
    };

/// PrestataireProfileResponse (GET /api/v1/users/me).
const profilBackendUsersMe = <String, dynamic>{
  'id': '6f1c2a9e-0000-4000-8000-000000000001',
  'nom': 'Awa Koné',
  'email': 'awa@example.com',
  'telephone': '0700000000',
  'photoUrl': null,
  'quartierNom': 'Cocody',
  'noteMoyenne': 4.5,
  'nbEvaluations': 2,
  'services': <dynamic>[],
  'evaluations': <dynamic>[],
};
