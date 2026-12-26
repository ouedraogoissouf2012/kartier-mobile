// Corps JSON calqués sur `StatutKycResponse` (kartier-backend main f601a85, `web/dto/response`) :
// `{statut, typeDocument, soumisLe, decideLe, motifRefus}`. Jackson écrit les nulls (aucun
// `@JsonInclude` dans le backend) et les dates `LocalDateTime` sans fuseau, secondes toujours écrites
// (`KycControllerTest` : `"soumisLe": "2026-12-24T10:15:30"`). Ni `cleDocument` ni `decidePar`.

const soumisLeBackend = '2026-12-24T10:15:30';
const decideLeBackend = '2026-12-24T13:15:30.123456';

Map<String, Object?> dossierBackend({
  String statut = 'NOT_SUBMITTED',
  String? typeDocument,
  String? soumisLe,
  String? decideLe,
  String? motifRefus,
}) =>
    {
      'statut': statut,
      'typeDocument': typeDocument,
      'soumisLe': soumisLe,
      'decideLe': decideLe,
      'motifRefus': motifRefus,
    };

Map<String, Object?> dossierNonSoumisBackend() => dossierBackend();

Map<String, Object?> dossierEnAttenteBackend({String typeDocument = 'JPEG'}) =>
    dossierBackend(statut: 'PENDING', typeDocument: typeDocument, soumisLe: soumisLeBackend);

Map<String, Object?> dossierValideBackend() => dossierBackend(
      statut: 'APPROVED',
      typeDocument: 'JPEG',
      soumisLe: soumisLeBackend,
      decideLe: decideLeBackend,
    );

Map<String, Object?> dossierRefuseBackend({String motif = 'Photo floue : les nom et date de naissance sont illisibles'}) =>
    dossierBackend(
      statut: 'REJECTED',
      typeDocument: 'PNG',
      soumisLe: soumisLeBackend,
      decideLe: decideLeBackend,
      motifRefus: motif,
    );

/// `ErrorResponse` du backend : `{status, message, timestamp}`.
Map<String, Object?> erreurBackend(int statut, String message) =>
    {'status': statut, 'message': message, 'timestamp': '2026-12-26T10:15:30.123456'};
