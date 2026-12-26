import 'dart:async';

import 'package:kartier_mobile/features/revue/domain/entities/revue_demande.dart';
import 'package:kartier_mobile/features/revue/domain/entities/saisie_revue.dart';
import 'package:kartier_mobile/features/revue/domain/repositories/revue_repository.dart';

import 'revues_exemples.dart';

/// Substitut en mémoire de [RevueRepository] : il rend [revue] à chaque consultation, applique une
/// note comme le serveur (en attente, ou révélée si l'autre partie a déjà noté), et enregistre les
/// appels. Les erreurs programmées sont levées telles quelles, à chaque appel.
class FakeRevueRepository implements RevueRepository {
  FakeRevueRepository({RevueDemande? revue}) : revue = revue ?? revueANoter();

  /// Ce que le serveur montre au lecteur.
  RevueDemande revue;

  /// Note que l'autre partie a déjà donnée, encore cachée : une note du lecteur la révèle.
  NoteRevue? noteCacheeDeLAutre;

  Object? erreurConsultation;
  Object? erreurNotation;

  /// Retient la réponse de l'appel tant qu'il n'est pas complété.
  Completer<void>? consultationRetenue;
  Completer<void>? notationRetenue;

  final List<String> consultations = [];
  final List<({String demandeId, SaisieRevue saisie})> notations = [];

  @override
  Future<RevueDemande> consulter(String demandeId) async {
    consultations.add(demandeId);
    await consultationRetenue?.future;
    final erreur = erreurConsultation;
    if (erreur != null) throw erreur;
    return revue;
  }

  @override
  Future<RevueDemande> noter(String demandeId, SaisieRevue saisie) async {
    notations.add((demandeId: demandeId, saisie: saisie));
    await notationRetenue?.future;
    final erreur = erreurNotation;
    if (erreur != null) throw erreur;
    final maintenant = DateTime.utc(2026, 12, 26, 10);
    final autre = noteCacheeDeLAutre;
    final donnee = NoteRevue(
      note: saisie.note,
      commentaire: saisie.commentaire,
      soumiseLe: maintenant,
      reveleeLe: autre == null ? revue.echeance! : maintenant,
    );
    revue = RevueDemande(
      demandeId: revue.demandeId,
      role: revue.role,
      statut: autre == null ? StatutRevue.enAttente : StatutRevue.revelee,
      echeance: revue.echeance,
      noteDonnee: donnee,
      noteRecue: autre == null
          ? null
          : NoteRevue(note: autre.note, commentaire: autre.commentaire, soumiseLe: autre.soumiseLe, reveleeLe: maintenant),
    );
    return revue;
  }
}
