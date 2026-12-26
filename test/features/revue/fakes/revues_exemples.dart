import 'package:kartier_mobile/features/revue/domain/entities/revue_demande.dart';

/// Revues et notes d'exemple, cohérentes avec ce que produit le serveur (`RevueDemande.vuePour`).

const idDemandeExemple = 'dddddddd-0000-0000-0000-000000000004';

/// Échéance des exemples : lundi 28 décembre 2026, 14:30 UTC (= heure d'Abidjan).
final echeanceExemple = DateTime.utc(2026, 12, 28, 14, 30);

NoteRevue noteExemple({int note = 4, String? commentaire = 'Travail soigné', DateTime? reveleeLe}) => NoteRevue(
      note: note,
      commentaire: commentaire,
      soumiseLe: DateTime.utc(2026, 12, 26, 9),
      reveleeLe: reveleeLe ?? echeanceExemple,
    );

RevueDemande revueExemple({
  StatutRevue statut = StatutRevue.aNoter,
  RoleRevue role = RoleRevue.client,
  DateTime? echeance,
  bool sansEcheance = false,
  NoteRevue? noteDonnee,
  NoteRevue? noteRecue,
  String demandeId = idDemandeExemple,
}) =>
    RevueDemande(
      demandeId: demandeId,
      role: role,
      statut: statut,
      echeance: sansEcheance ? null : (echeance ?? echeanceExemple),
      noteDonnee: noteDonnee,
      noteRecue: noteRecue,
    );

RevueDemande revueANoter({RoleRevue role = RoleRevue.client}) => revueExemple(role: role);

RevueDemande revueEnAttente({RoleRevue role = RoleRevue.client, NoteRevue? noteDonnee}) =>
    revueExemple(statut: StatutRevue.enAttente, role: role, noteDonnee: noteDonnee ?? noteExemple());

RevueDemande revueRevelee({RoleRevue role = RoleRevue.client, NoteRevue? noteDonnee, NoteRevue? noteRecue}) =>
    revueExemple(
      statut: StatutRevue.revelee,
      role: role,
      noteDonnee: noteDonnee,
      noteRecue: noteRecue ?? noteExemple(note: 5, commentaire: 'Client très agréable'),
    );

RevueDemande revueClose({RoleRevue role = RoleRevue.client, NoteRevue? noteDonnee}) =>
    revueExemple(statut: StatutRevue.close, role: role, noteDonnee: noteDonnee);

RevueDemande revueNonEvaluable({RoleRevue role = RoleRevue.client}) =>
    revueExemple(statut: StatutRevue.nonEvaluable, role: role, sansEcheance: true);
