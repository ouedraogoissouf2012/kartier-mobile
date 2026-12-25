import '../entities/demande_inscription.dart';
import '../entities/user.dart';

abstract class AuthRepository {
  Future<({String token, User user})> login({
    required String email,
    required String password,
  });

  /// Crée le compte décrit par [demande] et ouvre sa session.
  Future<({String token, User user})> register(DemandeInscription demande);

  Future<void> logout();
  Future<String?> getToken();
  Future<User?> getCurrentUser();
}
