import '../entities/user.dart';

abstract class AuthRepository {
  Future<({String token, User user})> login({
    required String email,
    required String password,
  });

  Future<({String token, User user})> register({
    required String nom,
    required String email,
    required String telephone,
    required String password,
    required UserRole role,
  });

  Future<void> logout();
  Future<String?> getToken();
  Future<User?> getCurrentUser();
}
