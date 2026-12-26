import 'failures.dart';

/// Pourquoi une lecture (profil, Trust Score…) a échoué, du point de vue de l'écran : chaque
/// écran en tire son propre message. Le classement repose sur le type de [Failure], jamais
/// sur le texte d'une exception.
enum CauseEchecChargement {
  /// Serveur injoignable : vérifier la connexion, puis réessayer.
  horsLigne,

  /// La ressource n'existe pas (404) : réessayer ne changerait rien.
  introuvable,

  /// Toute autre erreur (5xx, réponse inattendue…) : une nouvelle tentative peut réussir.
  inconnue;

  /// Une nouvelle tentative a-t-elle une chance d'aboutir ?
  bool get peutReessayer => this != introuvable;

  static CauseEchecChargement depuis(Object erreur) => switch (erreur) {
        NetworkFailure() => horsLigne,
        NotFoundFailure() => introuvable,
        _ => inconnue,
      };
}
