/// Pourquoi l'adresse du serveur fournie à la compilation est refusée (#22).
enum MotifConfigurationInvalide {
  /// Aucune valeur (ou une valeur vide) : jamais d'adresse par défaut.
  absente,

  /// Illisible : espace, saut de ligne, port non numérique…
  malformee,

  /// Autre chose que `https://` (ou `http://` en développement) : schéma absent, `ws://`, `ftp://`…
  schemaNonAutorise,

  /// Pas d'hôte (`https:///chemin`).
  hoteManquant,

  /// Identifiants dans l'adresse (`https://nom:secret@hôte`) : ils finiraient dans les journaux.
  identifiantsDansUrl,

  /// Requête (`?…`) ou fragment (`#…`) : l'adresse est une racine, les chemins de l'API s'y ajoutent.
  requeteOuFragment,

  /// Port hors de 1 à 65535.
  portInvalide,

  /// Segment vide (`//`) ou `.`/`..` dans le chemin.
  cheminInvalide,

  /// Le chemin désigne déjà l'API (`/api/v1`) ou le temps réel (`/ws`), que l'application ajoute elle-même.
  cheminDeLApi,

  /// HTTP en clair dans une version de production : le jeton et les messages circuleraient en clair.
  httpEnClairEnProduction,

  /// Hôte du poste de développement ou d'un réseau local dans une version de production : injoignable depuis le
  /// téléphone d'un utilisateur.
  hoteDeReseauLocalEnProduction,
}

/// L'adresse du serveur fournie à la compilation ne peut pas être utilisée : l'application ne démarre pas, plutôt que
/// de se rabattre sur une autre adresse (#22).
class ConfigurationServeurInvalide implements Exception {
  const ConfigurationServeurInvalide(this.motif, this.message, {this.valeur});

  final MotifConfigurationInvalide motif;

  /// Ce qui ne va pas et comment le corriger, pour la personne qui construit l'application.
  final String message;

  /// La valeur refusée, telle que fournie, identifiants masqués ; `null` si absente.
  final String? valeur;

  /// Écrit au journal de l'appareil, y compris en production (où seul `toString()` de l'erreur est imprimé).
  @override
  String toString() => 'ConfigurationServeurInvalide(${motif.name}) : $message';
}
