import '../entities/demande_inscription.dart';
import '../entities/user.dart';
import '../repositories/auth_repository.dart';

class RegisterUseCase {
  final AuthRepository _repository;

  const RegisterUseCase(this._repository);

  Future<({String token, User user})> execute(DemandeInscription demande) {
    return _repository.register(demande);
  }
}
