import '../entities/demande_inscription.dart';
import '../entities/user.dart';

abstract class AuthRepository {
  Future<({String token, User user})> login({
    required String email,
    required String password,
  });

  /// Crée le compte décrit par [demande] et ouvre sa session.
  Future<({String token, User user})> register(DemandeInscription demande);

  /// Ferme la session : jeton, utilisateur enregistré et données locales (copies, messages en
  /// attente, clé de chiffrement) sont effacés (#15). Ne lève pas pour un échec des données locales.
  Future<void> logout();
  Future<String?> getToken();

  /// L'utilisateur du jeton, lu sur le serveur. Lève une `Failure` sur une erreur de transport
  /// (`UnauthorizedFailure` si le jeton est refusé, `NetworkFailure` hors ligne…).
  Future<User?> getCurrentUser();

  /// L'utilisateur enregistré à la dernière connexion, pour rouvrir la session sans réseau (#25),
  /// ou `null`.
  Future<User?> getUtilisateurEnregistre();
}
