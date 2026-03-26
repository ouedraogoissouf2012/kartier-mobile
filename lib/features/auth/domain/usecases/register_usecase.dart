import '../entities/user.dart';
import '../repositories/auth_repository.dart';

class RegisterUseCase {
  final AuthRepository _repository;

  const RegisterUseCase(this._repository);

  Future<({String token, User user})> execute({
    required String nom,
    required String email,
    required String telephone,
    required String password,
    required UserRole role,
  }) {
    return _repository.register(
      nom: nom,
      email: email,
      telephone: telephone,
      password: password,
      role: role,
    );
  }
}
