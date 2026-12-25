import 'package:dio/dio.dart';
import '../models/auth_response_model.dart';
import '../../domain/entities/demande_inscription.dart';
import '../../domain/entities/role_inscription.dart';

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

  /// `POST /auth/register` (`RegisterRequest` du backend). Sans téléphone, la clé est
  /// omise : le backend enregistre alors `null` plutôt qu'une chaîne vide.
  Future<AuthResponseModel> register(DemandeInscription demande) async {
    final response = await _dio.post('/auth/register', data: {
      'nom': demande.nomComplet,
      'email': demande.email,
      if (demande.telephone != null) 'telephone': demande.telephone,
      'password': demande.motDePasse,
      'role': _roleApi(demande.role),
    });
    return AuthResponseModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<AuthResponseModel> getCurrentUser() async {
    final response = await _dio.get('/users/me');
    return AuthResponseModel.fromJson(response.data as Map<String, dynamic>);
  }

  /// Valeurs de l'enum `RoleInscription` du backend, les seules qu'il accepte (#20).
  static String _roleApi(RoleInscription role) => switch (role) {
        RoleInscription.client => 'CLIENT',
        RoleInscription.prestataire => 'PRESTATAIRE',
      };
}
