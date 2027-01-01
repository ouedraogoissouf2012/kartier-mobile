/// Une copie locale : la réponse du serveur telle qu'elle a été reçue (JSON décodé) et l'instant
/// de son enregistrement (UTC, horloge de l'appareil).
class EntreeCache {
  const EntreeCache({required this.json, required this.enregistreLe});

  final Object? json;
  final DateTime enregistreLe;
}

/// Copies locales des dernières lectures réussies (#15) : demandes, conversations, messages, mon
/// profil. Elles servent quand le serveur est indisponible. Chiffrées au repos, effacées à la
/// déconnexion.
///
/// Les clés sont des noms logiques (`demandes.mes`, `chat.messages.<id>`…), jamais une donnée
/// personnelle : elles ne sont pas chiffrées sur le disque.
abstract interface class CacheLectures {
  /// La copie enregistrée sous [cle], ou `null` s'il n'y en a pas (ou plus de lisible).
  Future<EntreeCache?> lire(String cle);

  /// Remplace la copie [cle] par [json] (sérialisable en JSON), datée de maintenant.
  Future<void> ecrire(String cle, Object? json);

  Future<void> effacer(String cle);
}
