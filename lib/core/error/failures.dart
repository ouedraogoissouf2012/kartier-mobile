import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable {
  final String message;
  const Failure(this.message);

  @override
  List<Object> get props => [message];
}

class ServerFailure extends Failure {
  const ServerFailure(super.message);
}

class NetworkFailure extends Failure {
  const NetworkFailure() : super('Pas de connexion internet');
}

class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure() : super('Session expirée. Veuillez vous reconnecter.');
}

class NotFoundFailure extends Failure {
  const NotFoundFailure(super.message);
}

/// 403 : le serveur refuse l'accès (ressource d'un autre utilisateur, rôle insuffisant).
/// Réessayer ne changerait rien.
class ForbiddenFailure extends Failure {
  const ForbiddenFailure() : super('Accès refusé');
}

/// Refus motivé du serveur : [motif] est l'explication qu'il destine à l'utilisateur (le
/// `message` d'un `ErrorResponse` du backend), absente si la réponse n'en porte pas de lisible.
/// Sans motif, [message] ne garde que le statut HTTP, jamais le corps brut de la réponse.
abstract class RefusMotiveFailure extends Failure {
  const RefusMotiveFailure(this.motif, int statut) : super(motif ?? 'Réponse HTTP $statut');

  final String? motif;

  @override
  List<Object> get props {
    final motif = this.motif;
    return [message, if (motif != null) motif];
  }
}

/// 400 : le serveur refuse la saisie (valeur hors bornes, texte trop long…).
class ValidationFailure extends RefusMotiveFailure {
  const ValidationFailure([String? motif]) : super(motif, 400);
}

/// 409 : l'état de la ressource sur le serveur ne permet pas l'opération (déjà faite, délai
/// écoulé…). L'écran relit alors l'état du serveur, qui fait autorité.
class ConflictFailure extends RefusMotiveFailure {
  const ConflictFailure([String? motif]) : super(motif, 409);
}

/// 413 : le fichier envoyé dépasse la taille que le serveur accepte (pièce d'identité au-delà de
/// 5 Mo…).
class PayloadTooLargeFailure extends RefusMotiveFailure {
  const PayloadTooLargeFailure([String? motif]) : super(motif, 413);
}

/// 415 : le serveur n'accepte pas le type de contenu de la requête (envoi qui n'est pas un
/// formulaire multipart…) : un défaut de l'application, que réessayer ne corrige pas.
class UnsupportedMediaTypeFailure extends RefusMotiveFailure {
  const UnsupportedMediaTypeFailure([String? motif]) : super(motif, 415);
}
