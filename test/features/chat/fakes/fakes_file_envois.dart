import 'dart:async';
import 'dart:collection';

import 'package:kartier_mobile/core/hors_ligne/planificateur.dart';
import 'package:kartier_mobile/features/chat/domain/entities/envoi_message.dart';
import 'package:kartier_mobile/features/chat/domain/entities/message.dart';
import 'package:kartier_mobile/features/chat/domain/repositories/file_envois.dart';
import 'package:kartier_mobile/features/chat/domain/services/expediteur_messages.dart';

/// [FileEnvois] en mémoire : garde une copie JSON de chaque envoi (comme le disque), journalise les
/// écritures (« idLocal:état » ou « -idLocal ») et peut échouer sur demande.
class FileEnvoisMemoire implements FileEnvois {
  final Map<String, Map<String, Object?>> disque = {};
  final List<String> journal = [];
  Object? erreurChargement;
  Object? erreurEcriture;

  List<EnvoiMessage> get enregistres =>
      [for (final json in disque.values) EnvoiMessage.depuisJson(json)]..sort((a, b) => a.ordre.compareTo(b.ordre));

  @override
  Future<List<EnvoiMessage>> charger() async {
    final erreur = erreurChargement;
    if (erreur != null) throw erreur;
    return enregistres;
  }

  @override
  Future<void> enregistrer(EnvoiMessage envoi) async {
    journal.add('${envoi.idLocal}:${envoi.etat.name}');
    final erreur = erreurEcriture;
    if (erreur != null) throw erreur;
    disque[envoi.idLocal] = Map.of(envoi.versJson());
  }

  @override
  Future<void> retirer(String idLocal) async {
    journal.add('-$idLocal');
    final erreur = erreurEcriture;
    if (erreur != null) throw erreur;
    disque.remove(idLocal);
  }
}

/// Issue programmée d'un envoi : livré (le serveur rend [message]), ou échec [erreur]. Si
/// [retenue] est donné, l'envoi attend ce signal avant de répondre (requête en vol).
class IssueEnvoi {
  IssueEnvoi.livre(ChatMessage this.message, {this.retenue}) : erreur = null;
  IssueEnvoi.echec(Object this.erreur, {this.retenue}) : message = null;

  final ChatMessage? message;
  final Object? erreur;
  final Completer<void>? retenue;
}

/// [ExpediteurMessages] programmable : chaque appel consomme la prochaine [IssueEnvoi] ; sans issue
/// programmée, le message est livré avec l'identifiant `srv-<n>`.
class ExpediteurProgramme implements ExpediteurMessages {
  final Queue<IssueEnvoi> issues = Queue();
  final List<({String conversationId, String contenu})> appels = [];
  int _livres = 0;

  void programmer(IssueEnvoi issue) => issues.add(issue);

  @override
  Future<ChatMessage> envoyer({required String conversationId, required String contenu}) async {
    appels.add((conversationId: conversationId, contenu: contenu));
    final issue = issues.isEmpty ? null : issues.removeFirst();
    final retenue = issue?.retenue;
    if (retenue != null) await retenue.future;
    final erreur = issue?.erreur;
    if (erreur != null) throw erreur;
    return issue?.message ??
        ChatMessage(
          id: 'srv-${++_livres}',
          conversationId: conversationId,
          auteurId: 'u-client-1',
          auteurNom: 'Yao Kouassi',
          contenu: contenu,
          lu: false,
          createdAt: DateTime(2026, 12, 26, 10),
        );
  }
}

/// [Planificateur] piloté par le test : rien ne s'exécute seul ; [declencher] lance la tâche
/// active (la dernière non annulée).
class PlanificateurManuel implements Planificateur {
  final List<TacheManuelle> taches = [];

  TacheManuelle? get active => taches.where((t) => !t.annulee && !t.executee).lastOrNull;

  /// Délais des tâches planifiées, dans l'ordre.
  List<Duration> get delais => [for (final t in taches) t.delai];

  void declencher() {
    final tache = active;
    if (tache == null) throw StateError('aucune tâche planifiée active');
    tache.executee = true;
    tache.action();
  }

  @override
  TachePlanifiee planifier(Duration delai, void Function() action) {
    final tache = TacheManuelle(delai, action);
    taches.add(tache);
    return tache;
  }
}

class TacheManuelle implements TachePlanifiee {
  TacheManuelle(this.delai, this.action);

  final Duration delai;
  final void Function() action;
  bool annulee = false;
  bool executee = false;

  @override
  void annuler() => annulee = true;
}
