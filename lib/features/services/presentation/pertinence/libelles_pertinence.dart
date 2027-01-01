import '../../domain/entities/classement_recherche.dart';
import '../../domain/entities/pertinence_matching.dart';
import '../../domain/entities/service_offert.dart';

/// Textes de la pertinence d'un résultat de recherche (#17), présentés à l'utilisateur.
///
/// Mêmes libellés que le web (kartier-frontend #36, `explicationClassement`) : « Proximité »,
/// « Trust Score », « Disponibilité », « Historique avec vous », points « 26,3 pts sur 35 », score
/// arrondi à l'unité. Ils disent ce que le serveur a mesuré, et rien de plus : le score n'est jamais
/// recalculé, un critère inconnu n'est jamais nommé au hasard.
abstract final class LibellesPertinence {
  static const meilleureCorrespondance = 'Meilleure correspondance';

  static const titreExplication = 'Pourquoi ce classement ?';

  static const sensMeilleureCorrespondance = '$meilleureCorrespondance : l’un des '
      '${ClassementRecherche.nombreMeilleuresCorrespondances} résultats les plus pertinents de votre recherche.';

  static const introduction =
      'Les résultats sont classés du plus pertinent au moins pertinent. Ce qui a compté, sur 100 points :';

  static const departage = 'À pertinence égale, le prestataire le plus proche passe devant.';

  /// En tête de la liste des résultats.
  static const legendeClassement = 'Classés du plus pertinent au moins pertinent';

  /// Bouton de la carte du résultat : « Pertinence 71/100 ».
  static String bouton(PertinenceMatching pertinence) => 'Pertinence ${_score(pertinence)}/100';

  /// Le bouton pour les lecteurs d'écran : le score « sur 100 », puis ce qu'il ouvre.
  static String boutonSemantique(PertinenceMatching pertinence) =>
      'Pertinence : ${_score(pertinence)} sur 100. $titreExplication';

  /// En-tête de l'explication : « Pertinence : 71 / 100 ».
  static String enTete(PertinenceMatching pertinence) => 'Pertinence : ${_score(pertinence)} / 100';

  static String enTeteSemantique(PertinenceMatching pertinence) => 'Pertinence : ${_score(pertinence)} sur 100';

  static String critere(CritereMatching? critere) => switch (critere) {
        CritereMatching.distance => 'Proximité',
        CritereMatching.trustScore => 'Trust Score',
        CritereMatching.disponibilite => 'Disponibilité',
        CritereMatching.historique => 'Historique avec vous',
        null => 'Autre critère',
      };

  /// Ce que le serveur a mesuré pour ce critère ; `null` pour un critère inconnu mesuré (rien à
  /// en dire sans l'inventer).
  static String? fait(
    MesureCritereMatching mesure, {
    required PertinenceMatching pertinence,
    required ServiceOffert service,
  }) =>
      _fait(mesure, pertinence: pertinence, service: service, lu: false);

  /// Points apportés au score, au dixième : « 26,3 pts sur 35 ».
  static String points(MesureCritereMatching mesure) => '${_dixieme(mesure.points)} pts sur ${mesure.poids}';

  /// En toutes lettres, accordé : singulier au-dessous de 2 (« 0,0 point », « 1,5 point »).
  static String pointsSemantique(MesureCritereMatching mesure) {
    final nom = (mesure.points * 10).round() < 20 ? 'point' : 'points';
    return '${_dixieme(mesure.points)} $nom sur ${mesure.poids}';
  }

  /// Une ligne de l'explication pour les lecteurs d'écran : critère, fait, points.
  static String ligneSemantique(
    MesureCritereMatching mesure, {
    required PertinenceMatching pertinence,
    required ServiceOffert service,
  }) {
    final fait = _fait(mesure, pertinence: pertinence, service: service, lu: true);
    final debut = fait == null ? critere(mesure.critere) : '${critere(mesure.critere)} : $fait';
    return '$debut. ${pointsSemantique(mesure)}';
  }

  /// [lu] : pour un lecteur d'écran (« 85 sur 100 » au lieu de « 85 / 100 »).
  static String? _fait(
    MesureCritereMatching mesure, {
    required PertinenceMatching pertinence,
    required ServiceOffert service,
    required bool lu,
  }) {
    switch (mesure.critere) {
      case CritereMatching.distance:
        final rayon = '${_nombre(pertinence.rayonKm)} km';
        return service.distanceKm == null ? 'Rayon de $rayon' : '${service.distanceLabel} (rayon de $rayon)';
      case CritereMatching.trustScore:
        final trustScore = pertinence.trustScore;
        if (trustScore == null) return 'Pas encore calculé : valeur neutre';
        return lu ? '$trustScore sur 100' : '$trustScore / 100';
      case CritereMatching.disponibilite:
        return switch (pertinence.demandesEnCours) {
          0 => 'Aucune demande en cours',
          1 => '1 demande en cours',
          final n => '$n demandes en cours',
        };
      case CritereMatching.historique:
        return switch (pertinence.collaborations) {
          0 => 'Aucune prestation réussie avec vous',
          1 => '1 prestation réussie avec vous',
          final n => '$n prestations réussies avec vous',
        };
      case null:
        return mesure.neutre ? 'Valeur neutre' : null;
    }
  }

  /// Score arrondi à l'unité (70,5 → 71), comme le web.
  static int _score(PertinenceMatching pertinence) => pertinence.score.round();

  /// Toujours une décimale, virgule : « 26,3 », « 10,0 ».
  static String _dixieme(double valeur) {
    final dixiemes = (valeur * 10).round();
    return '${dixiemes ~/ 10},${dixiemes % 10}';
  }

  /// Au plus une décimale, sans « ,0 » inutile : « 5 », « 2,5 ».
  static String _nombre(double valeur) {
    final dixiemes = (valeur * 10).round();
    final decimale = dixiemes % 10;
    return decimale == 0 ? '${dixiemes ~/ 10}' : '${dixiemes ~/ 10},$decimale';
  }
}
