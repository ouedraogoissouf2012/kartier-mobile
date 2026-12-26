import 'package:equatable/equatable.dart';

import 'niveau_confiance.dart';

/// Ce qu'un écran sait du Trust Score d'un prestataire pour le résumer en un badge : le score
/// seul, ou le fait qu'il n'est pas encore calculé. Le détail des critères n'en fait pas
/// partie (voir `TrustScore`).
///
/// Un résultat de recherche le reçoit tel quel du serveur (`detailMatching.trustScore`, #13) ;
/// un profil le tire du Trust Score complet (`TrustScore.apercu`).
class ApercuTrustScore extends Equatable {
  /// Score calculé, de 0 à 100. Lève une [RangeError] hors de cet intervalle.
  ApercuTrustScore.calcule(int score) : score = RangeError.checkValueInInterval(score, 0, 100, 'score');

  /// Pas encore de score : trop peu d'activité pour le calculer. Ni bon, ni mauvais.
  const ApercuTrustScore.nonCalcule() : score = null;

  /// De 0 à 100, ou `null` s'il n'est pas encore calculé (jamais 0 à la place).
  final int? score;

  bool get estCalcule => score != null;

  /// Lecture du score en niveau ; `null` sans score.
  NiveauConfiance? get niveau => switch (score) {
        final int valeur => NiveauConfiance.duScore(valeur),
        null => null,
      };

  @override
  List<Object?> get props => [score];
}
