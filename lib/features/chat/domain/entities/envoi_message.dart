import 'package:equatable/equatable.dart';

/// Où en est un message texte déposé dans la file d'envoi (#15).
enum EtatEnvoi {
  /// À envoyer : jamais tenté, ou dernier essai sans atteindre le serveur (pas de réseau), ou renvoi
  /// demandé par l'utilisateur. La file l'envoie d'elle-même.
  aEnvoyer,

  /// Requête partie, réponse attendue. Noté sur le disque AVANT l'envoi : retrouvé ainsi au
  /// démarrage, il signale une application tuée pendant l'envoi, donc un résultat inconnu.
  enCours,

  /// Le serveur l'a peut-être enregistré (réponse perdue, erreur 5xx) : sans clé d'idempotence côté
  /// serveur, le renvoyer peut créer un doublon. La file ne le renvoie pas d'elle-même : il est
  /// confirmé s'il apparaît dans la conversation, sinon l'utilisateur décide.
  nonConfirme,

  /// Refusé par le serveur (4xx) : le renvoyer tel quel donnerait le même refus.
  refuse,
}

/// Un message texte écrit par l'utilisateur et pas encore confirmé par le serveur (#15). Gardé
/// dans le coffre chiffré jusqu'à sa livraison, son abandon ou la déconnexion.
class EnvoiMessage extends Equatable {
  const EnvoiMessage({
    required this.idLocal,
    required this.conversationId,
    required this.contenu,
    required this.creeLe,
    required this.ordre,
    this.etat = EtatEnvoi.aEnvoyer,
    this.motifRefus,
    this.dejaVus = const {},
  });

  /// Identifiant tiré au hasard sur l'appareil ; jamais transmis au serveur.
  final String idLocal;
  final String conversationId;
  final String contenu;

  /// Instant du dépôt (UTC, horloge de l'appareil).
  final DateTime creeLe;

  /// Rang de dépôt, strictement croissant : l'ordre d'envoi, même pour deux dépôts de la même
  /// milliseconde.
  final int ordre;

  final EtatEnvoi etat;

  /// Explication du serveur pour un envoi [EtatEnvoi.refuse], si elle est lisible.
  final String? motifRefus;

  /// Identifiants des messages de l'utilisateur, de même texte, déjà présents dans la conversation
  /// au moment du dépôt : ils ne peuvent pas être la livraison de celui-ci (rapprochement d'un envoi
  /// non confirmé avec la conversation relue).
  final Set<String> dejaVus;

  /// L'utilisateur peut-il le renvoyer à la main ? Seulement s'il n'est pas déjà en route.
  bool get peutEtreRenvoye => etat == EtatEnvoi.nonConfirme || etat == EtatEnvoi.aEnvoyer;

  /// Peut-il être abandonné ? Pas pendant que sa requête est en vol : son sort est alors inconnu.
  bool get peutEtreAbandonne => etat != EtatEnvoi.enCours;

  EnvoiMessage copyWith({EtatEnvoi? etat, String? motifRefus}) => EnvoiMessage(
        idLocal: idLocal,
        conversationId: conversationId,
        contenu: contenu,
        creeLe: creeLe,
        ordre: ordre,
        etat: etat ?? this.etat,
        motifRefus: (etat ?? this.etat) == EtatEnvoi.refuse ? (motifRefus ?? this.motifRefus) : null,
        dejaVus: dejaVus,
      );

  Map<String, Object?> versJson() => {
        'idLocal': idLocal,
        'conversationId': conversationId,
        'contenu': contenu,
        'creeLe': creeLe.toUtc().toIso8601String(),
        'ordre': ordre,
        'etat': etat.name,
        'motifRefus': motifRefus,
        'dejaVus': dejaVus.toList(),
      };

  /// Relit [versJson] ; lève une [FormatException] sur toute forme inattendue (entrée d'une autre
  /// version, fichier abîmé), pour que la file l'écarte au lieu de la mal relire.
  static EnvoiMessage depuisJson(Object? json) {
    if (json is! Map<String, dynamic>) throw const FormatException('envoi : objet attendu');
    T champ<T>(String nom) {
      final valeur = json[nom];
      if (valeur is! T) throw FormatException('envoi : champ « $nom » invalide');
      return valeur;
    }

    final creeLe = DateTime.tryParse(champ<String>('creeLe'));
    if (creeLe == null) throw const FormatException('envoi : date de dépôt invalide');
    final nomEtat = champ<String>('etat');
    final etat = EtatEnvoi.values.where((e) => e.name == nomEtat).firstOrNull;
    if (etat == null) throw FormatException('envoi : état inconnu « $nomEtat »');
    final dejaVus = champ<List<dynamic>>('dejaVus');
    if (dejaVus.any((id) => id is! String)) throw const FormatException('envoi : identifiants invalides');
    return EnvoiMessage(
      idLocal: champ<String>('idLocal'),
      conversationId: champ<String>('conversationId'),
      contenu: champ<String>('contenu'),
      creeLe: creeLe.toUtc(),
      ordre: champ<int>('ordre'),
      etat: etat,
      motifRefus: champ<String?>('motifRefus'),
      dejaVus: dejaVus.cast<String>().toSet(),
    );
  }

  @override
  List<Object?> get props =>
      [idLocal, conversationId, contenu, creeLe, ordre, etat, motifRefus, dejaVus];
}
