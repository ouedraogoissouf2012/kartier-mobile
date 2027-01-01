import 'package:equatable/equatable.dart';

/// Échec d'une écriture qui n'est PAS idempotente côté serveur (envoi d'un message, #15) : la
/// question n'est pas seulement « pourquoi », mais « le serveur l'a-t-il enregistrée ? ». Le
/// backend n'accepte aucune clé d'idempotence : renvoyer une requête qu'il a déjà enregistrée crée
/// un doublon. Seule [EnvoiNonParvenu] se renvoie donc sans risque.
sealed class EchecEnvoi extends Equatable implements Exception {
  const EchecEnvoi();

  @override
  List<Object?> get props => const [];
}

/// La requête n'a pas atteint le serveur (connexion jamais établie), ou le serveur dit
/// explicitement ne pas l'avoir traitée (408, 429) : la renvoyer ne crée pas de doublon.
final class EnvoiNonParvenu extends EchecEnvoi {
  const EnvoiNonParvenu();
}

/// La requête est partie, la réponse manque ou signale une erreur interne (délai de réponse,
/// connexion coupée, 5xx) : le serveur l'a peut-être enregistrée. La renvoyer peut créer un
/// doublon ; c'est à l'utilisateur d'en décider, une fois la conversation relue.
final class EnvoiIncertain extends EchecEnvoi {
  const EnvoiIncertain();
}

/// Le serveur a refusé la requête (4xx) : la renvoyer telle quelle donnerait le même refus.
/// [motif] est le message du serveur destiné à l'utilisateur, s'il est lisible.
final class EnvoiRefuse extends EchecEnvoi {
  const EnvoiRefuse({required this.statut, this.motif});

  final int statut;
  final String? motif;

  @override
  List<Object?> get props => [statut, motif];
}

/// 401 : le jeton n'est plus accepté. La requête n'a pas été traitée ; elle pourra partir après
/// une nouvelle connexion.
final class EnvoiSessionRefusee extends EchecEnvoi {
  const EnvoiSessionRefusee();
}
