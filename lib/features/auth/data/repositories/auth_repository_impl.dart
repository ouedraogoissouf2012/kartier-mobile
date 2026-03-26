import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../domain/entities/user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_datasource.dart';
import '../../../../core/constants/app_constants.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDatasource _remote;
  final FlutterSecureStorage _storage;

  const AuthRepositoryImpl(this._remote, this._storage);

  @override
  Future<({String token, User user})> login({
    required String email,
    required String password,
  }) async {
    final model = await _remote.login(email: email, password: password);
    await _storage.write(key: AppConstants.tokenKey, value: model.token);
    return (token: model.token, user: model.toUser());
  }

  @override
  Future<({String token, User user})> register({
    required String nom,
    required String email,
    required String telephone,
    required String password,
    required UserRole role,
  }) async {
    final model = await _remote.register(
      nom: nom,
      email: email,
      telephone: telephone,
      password: password,
      role: role,
    );
    await _storage.write(key: AppConstants.tokenKey, value: model.token);
    return (token: model.token, user: model.toUser());
  }

  @override
  Future<void> logout() async {
    await _storage.delete(key: AppConstants.tokenKey);
  }

  @override
  Future<String?> getToken() {
    return _storage.read(key: AppConstants.tokenKey);
  }

  @override
  Future<User?> getCurrentUser() async {
    final model = await _remote.getCurrentUser();
    return model.toUser();
  }
}
