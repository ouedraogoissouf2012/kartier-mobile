import 'package:equatable/equatable.dart';

import 'apercu_trust_score.dart';

/// Le score a-t-il pu être calculé ? Un prestataire sans historique suffisant n'a pas de
/// score : ni bon, ni mauvais.
enum StatutTrustScore { calcule, nonCalcule }

/// Les critères du Trust Score (backend #6), dans l'ordre de la formule.
enum CritereTrustScore {
  /// Note moyenne des avis révélés, ramenée de [1, 5] à [0, 100].
  note,

  /// Part des demandes clôturées qui ont été menées à terme.
  completion,

  /// Rapidité de réponse : aucune source côté serveur aujourd'hui (backend #56).
  tempsReponse,

  /// Compte vérifié par l'équipe Kartier (100) ou non (0).
  verification,

  /// Absence de litiges perdus.
  litiges,
}

/// État d'un critère : seul un critère [disponible] entre dans le score.
enum StatutFacteur {
  /// Mesuré sur assez d'observations : il a une valeur et pèse dans le score.
  disponible,

  /// Trop peu d'observations : ni valeur, ni poids.
  insuffisant,

  /// Aucune source de données : ni valeur, ni poids.
  indisponible,
}

/// Détail d'un critère du score.
class FacteurTrustScore extends Equatable {
  const FacteurTrustScore({
    required this.critere,
    required this.poids,
    required this.statut,
    this.valeur,
    this.observations,
  });

  final CritereTrustScore critere;

  /// Poids nominal dans la formule, en points de pourcentage.
  final int poids;

  final StatutFacteur statut;

  /// De 0 à 100, au dixième ; seulement si le critère est [StatutFacteur.disponible].
  final double? valeur;

  /// Nombre d'observations (avis, demandes clôturées…) ; absent si le critère est
  /// [StatutFacteur.indisponible].
  final int? observations;

  @override
  List<Object?> get props => [critere, poids, statut, valeur, observations];
}

/// Score de confiance d'un prestataire, tel que le serveur le calcule (rien n'est recalculé
/// ici).
class TrustScore extends Equatable {
  const TrustScore({
    required this.statut,
    required this.score,
    required this.couverture,
    required this.facteurs,
  });

  final StatutTrustScore statut;

  /// De 0 à 100 si [statut] vaut [StatutTrustScore.calcule], absent sinon.
  final int? score;

  /// Part de la formule appuyée sur des données, en % (somme des poids des critères
  /// retenus) ; 0 quand le score n'est pas calculé.
  final int couverture;

  /// Les critères, dans l'ordre de la formule.
  final List<FacteurTrustScore> facteurs;

  bool get estCalcule => statut == StatutTrustScore.calcule;

  /// Le score seul, pour un badge (#10).
  ApercuTrustScore get apercu => switch (score) {
        final int valeur => ApercuTrustScore.calcule(valeur),
        null => const ApercuTrustScore.nonCalcule(),
      };

  FacteurTrustScore? facteur(CritereTrustScore critere) =>
      facteurs.where((f) => f.critere == critere).firstOrNull;

  /// Compte vérifié par l'équipe Kartier (drapeau administrateur `verifie`, le même que
  /// l'icône des résultats de recherche). `null` si le serveur ne le dit pas : l'absence
  /// d'information n'est jamais présentée comme un refus.
  ///
  /// Ce n'est pas encore la certification issue du KYC : la décision KYC ne modifie pas ce
  /// drapeau tant que le backend #38 n'est pas fait.
  bool? get compteVerifie {
    final valeur = facteur(CritereTrustScore.verification)?.valeur;
    if (valeur == null) return null;
    return valeur == 100;
  }

  @override
  List<Object?> get props => [statut, score, couverture, facteurs];
}
