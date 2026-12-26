import 'dart:convert';

import '../../domain/entities/user.dart';

/// L'utilisateur de la session, gardé dans le stockage sécurisé à la connexion (#15) : il permet de
/// rouvrir la session sans réseau (#25). Seuls l'identifiant, le nom, l'email et le rôle — ce que
/// renvoie la connexion — sont gardés.
abstract final class UtilisateurEnregistre {
  static String versJson(User utilisateur) => jsonEncode({
        'id': utilisateur.id,
        'nom': utilisateur.nom,
        'email': utilisateur.email,
        'role': utilisateur.role.name,
      });

  /// L'utilisateur relu, ou `null` si [brut] est absent ou illisible (autre version, valeur abîmée) :
  /// la session n'est alors pas rouverte hors ligne, rien de plus.
  static User? depuisJson(String? brut) {
    if (brut == null) return null;
    try {
      final json = jsonDecode(brut);
      if (json is! Map<String, dynamic>) return null;
      final id = json['id'];
      final nom = json['nom'];
      final email = json['email'];
      final role = UserRole.values.where((r) => r.name == json['role']).firstOrNull;
      if (id is! String || id.isEmpty || nom is! String || email is! String || role == null) return null;
      return User(id: id, nom: nom, email: email, role: role);
    } on FormatException {
      return null;
    }
  }
}
