import '../../../core/error/failures.dart';

/// Texte d'un échec de lecture d'une liste de demandes, sans détail technique (#15) : jamais le
/// texte d'une exception ni un statut HTTP.
String messageEchecLectureDemandes(Object erreur) => switch (erreur) {
      NetworkFailure() => 'Erreur : pas de connexion, et aucune demande enregistrée sur l’appareil',
      UnauthorizedFailure(:final message) || ForbiddenFailure(:final message) => 'Erreur : $message',
      _ => 'Erreur : les demandes n’ont pas pu être chargées',
    };
