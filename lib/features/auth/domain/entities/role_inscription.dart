import 'user.dart';

/// Profil qu'un visiteur choisit lui-même en créant son compte.
///
/// Miroir de `RoleInscription` du backend (#20) : un administrateur est nommé, jamais
/// auto-inscrit. Type dédié plutôt que [UserRole] pour qu'une inscription d'administrateur
/// soit impossible à écrire côté mobile, et pas seulement refusée par le serveur.
enum RoleInscription {
  client,
  prestataire;

  /// Rôle du compte une fois créé.
  UserRole get role => switch (this) {
        RoleInscription.client => UserRole.client,
        RoleInscription.prestataire => UserRole.prestataire,
      };
}
