import 'package:dio/dio.dart';
import '../models/auth_response_model.dart';
import '../../domain/entities/user.dart';

class AuthRemoteDatasource {
  final Dio _dio;

  const AuthRemoteDatasource(this._dio);

  Future<AuthResponseModel> login({
    required String email,
    required String password,
  }) async {
    final response = await _dio.post('/auth/login', data: {
      'email': email,
      'password': password,
    });
    return AuthResponseModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<AuthResponseModel> register({
    required String nom,
    required String email,
    required String telephone,
    required String password,
    required UserRole role,
  }) async {
    final response = await _dio.post('/auth/register', data: {
      'nom': nom,
      'email': email,
      'telephone': telephone,
      'password': password,
      'role': role.name.toUpperCase(),
    });
    return AuthResponseModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<AuthResponseModel> getCurrentUser() async {
    final response = await _dio.get('/users/me');
    return AuthResponseModel.fromJson(response.data as Map<String, dynamic>);
  }
}
