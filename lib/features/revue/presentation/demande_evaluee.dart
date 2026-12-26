import 'package:equatable/equatable.dart';

import '../domain/entities/revue_demande.dart';

/// Ce que la feuille d'évaluation montre de la demande évaluée, tel que la liste des demandes le
/// connaît. Les noms ne servent qu'à l'affichage : l'évalué est choisi par le serveur.
class DemandeEvaluee extends Equatable {
  const DemandeEvaluee({required this.id, required this.titre, this.clientNom, this.prestataireNom});

  final String id;
  final String titre;
  final String? clientNom;
  final String? prestataireNom;

  /// Nom de l'autre partie pour un lecteur de rôle [role] (le rôle vient du serveur) ; `null` s'il
  /// est inconnu.
  String? nomAutrePartie(RoleRevue role) {
    final nom = switch (role) {
      RoleRevue.client => prestataireNom,
      RoleRevue.prestataire => clientNom,
    };
    if (nom == null || nom.trim().isEmpty) return null;
    return nom.trim();
  }

  @override
  List<Object?> get props => [id, titre, clientNom, prestataireNom];
}
