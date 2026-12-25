import 'package:equatable/equatable.dart';

import 'regles_inscription.dart';
import 'role_inscription.dart';

/// Demande de création de compte, telle que saisie puis nettoyée.
///
/// Les valeurs sont normalisées dès la construction (espaces des noms et de l'email,
/// séparateurs du téléphone) : deux saisies équivalentes donnent la même demande.
/// Le mot de passe, lui, est conservé tel quel.
class DemandeInscription extends Equatable {
  DemandeInscription({
    required String prenom,
    required String nom,
    required String email,
    String? telephone,
    required this.motDePasse,
    required this.role,
  })  : prenom = ReglesInscription.nettoyerNom(prenom),
        nom = ReglesInscription.nettoyerNom(nom),
        email = ReglesInscription.nettoyerEmail(email),
        telephone = ReglesInscription.normaliserTelephone(telephone);

  final String prenom;
  final String nom;
  final String email;

  /// `null` si aucun numéro n'a été saisi.
  final String? telephone;
  final String motDePasse;
  final RoleInscription role;

  /// Valeur du champ unique `nom` du backend, qui ne distingue pas prénom et nom.
  String get nomComplet => ReglesInscription.nomComplet(prenom, nom);

  @override
  List<Object?> get props => [prenom, nom, email, telephone, motDePasse, role];

  /// Le mot de passe n'apparaît jamais, même dans un journal ou un message d'échec de test.
  @override
  String toString() => 'DemandeInscription(prenom: $prenom, nom: $nom, email: $email, '
      'telephone: $telephone, role: ${role.name}, motDePasse: <masqué>)';
}
