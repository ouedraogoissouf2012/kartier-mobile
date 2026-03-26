import '../../domain/entities/user.dart';

class AuthResponseModel {
  final String token;
  final String userId;
  final String nom;
  final String email;
  final String role;

  const AuthResponseModel({
    required this.token,
    required this.userId,
    required this.nom,
    required this.email,
    required this.role,
  });

  factory AuthResponseModel.fromJson(Map<String, dynamic> json) {
    return AuthResponseModel(
      token: json['token'] as String,
      userId: json['userId'] as String,
      nom: json['nom'] as String,
      email: json['email'] as String,
      role: json['role'] as String,
    );
  }

  User toUser() {
    return User(
      id: userId,
      nom: nom,
      email: email,
      role: UserRole.values.firstWhere(
        (r) => r.name.toUpperCase() == role,
        orElse: () => UserRole.client,
      ),
    );
  }
}
