// Corps JSON calqués sur `RevueResponse` (kartier-backend, PR #59) et sur les valeurs prouvées par
// `RevueDemandeControllerTest` : dates `LocalDateTime` sans fuseau (`"2026-12-23T10:00:00"`), rôle
// `CLIENT` / `PRESTATAIRE`, statut `NON_EVALUABLE` / `A_NOTER` / `EN_ATTENTE` / `REVELEE` /
// `CLOSE`. Jackson écrit les nulls : `"noteRecue": null` est présent tant que la note n'est pas
// révélée.

const idDemandeRevue = 'dddddddd-0000-0000-0000-000000000004';

/// Échéance des exemples : clôture de la demande (21/12 10:00) + 72 h.
const echeanceRevue = '2026-12-23T10:00:00';

Map<String, Object?> noteBackend({
  int note = 4,
  String? commentaire = 'Bien',
  String soumiseLe = '2026-12-21T08:00:00',
  String reveleeLe = echeanceRevue,
}) =>
    {'note': note, 'commentaire': commentaire, 'soumiseLe': soumiseLe, 'reveleeLe': reveleeLe};

Map<String, Object?> revueBackend({
  String demandeId = idDemandeRevue,
  String role = 'CLIENT',
  String statut = 'A_NOTER',
  String? echeance = echeanceRevue,
  Map<String, Object?>? noteDonnee,
  Map<String, Object?>? noteRecue,
}) =>
    {
      'demandeId': demandeId,
      'role': role,
      'statut': statut,
      'echeance': echeance,
      'noteDonnee': noteDonnee,
      'noteRecue': noteRecue,
    };

/// Corps d'erreur du backend (`ErrorResponse`).
Map<String, Object?> erreurBackend(int statut, String message) =>
    {'status': statut, 'message': message, 'timestamp': '2026-12-26T10:15:30.123456'};
