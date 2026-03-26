enum UserRole { client, prestataire, admin }

class User {
  final String id;
  final String nom;
  final String email;
  final String? telephone;
  final UserRole role;
  final String? photoUrl;
  final String? quartierId;

  const User({
    required this.id,
    required this.nom,
    required this.email,
    this.telephone,
    required this.role,
    this.photoUrl,
    this.quartierId,
  });

  bool get isPrestataire => role == UserRole.prestataire;
  bool get isAdmin => role == UserRole.admin;
}
