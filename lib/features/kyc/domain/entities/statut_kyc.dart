/// Où en est la vérification d'identité du prestataire (kartier-backend `StatutKyc`, #8).
enum StatutKyc {
  /// Aucune pièce envoyée.
  nonSoumis,

  /// Pièce envoyée, en attente de l'examen d'un administrateur.
  enAttente,

  /// Identité vérifiée : définitif.
  validee,

  /// Pièce refusée, avec un motif : une autre peut être envoyée.
  refusee;

  /// Une pièce s'envoie si aucune ne l'a été, ou si la précédente a été refusée ; jamais pendant
  /// l'examen ni après validation. Même règle que le serveur, qui refuse sinon l'envoi (409).
  bool get permetSoumission => switch (this) {
        nonSoumis || refusee => true,
        enAttente || validee => false,
      };
}
