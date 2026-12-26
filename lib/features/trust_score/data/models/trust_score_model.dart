import '../../domain/entities/trust_score.dart';

/// Décodage de `TrustScoreResponse` (kartier-backend, `GET /prestataires/{id}/trust-score`).
///
/// La réponse est validée plutôt que lue par transtypages : un score présenté comme un gage
/// de confiance ne doit jamais être inventé, ni déduit d'une réponse incohérente. Toute
/// anomalie lève une [FormatException], que le repository traduit en échec.
///
/// Seule tolérance : un critère au code inconnu (ajouté plus tard au serveur) est ignoré.
/// L'écran ne saurait pas l'expliquer ; le score, calculé par le serveur, reste exact.
abstract final class TrustScoreModel {
  static const _statuts = {
    'CALCULE': StatutTrustScore.calcule,
    'NON_CALCULE': StatutTrustScore.nonCalcule,
  };

  static const _criteres = {
    'NOTE': CritereTrustScore.note,
    'COMPLETION': CritereTrustScore.completion,
    'TEMPS_REPONSE': CritereTrustScore.tempsReponse,
    'VERIFICATION': CritereTrustScore.verification,
    'LITIGES': CritereTrustScore.litiges,
  };

  static const _statutsFacteur = {
    'DISPONIBLE': StatutFacteur.disponible,
    'INSUFFISANT': StatutFacteur.insuffisant,
    'INDISPONIBLE': StatutFacteur.indisponible,
  };

  static TrustScore depuisJson(Object? corps) {
    final json = _objet(corps, 'Trust Score');
    final statut = _parmi(_statuts, json['statut'], 'statut');
    final score = _entierOuNul(json['score'], 'score');
    if ((statut == StatutTrustScore.calcule) != (score != null)) {
      throw FormatException('Un score existe si et seulement si il est calculé (statut $statut, score $score)');
    }
    if (score != null) _pourcentage(score, 'score');
    final couverture = _pourcentage(_entier(json['couverture'], 'couverture'), 'couverture');

    final metriques = json['metriques'];
    if (metriques is! List) throw const FormatException('metriques : liste attendue');
    final facteurs = <FacteurTrustScore>[];
    for (final metrique in metriques) {
      final facteur = _facteur(_objet(metrique, 'métrique'));
      if (facteur == null) continue;
      if (facteurs.any((f) => f.critere == facteur.critere)) {
        throw FormatException('Critère ${facteur.critere.name} présent deux fois');
      }
      facteurs.add(facteur);
    }

    return TrustScore(statut: statut, score: score, couverture: couverture, facteurs: facteurs);
  }

  /// `null` pour un critère au code inconnu.
  static FacteurTrustScore? _facteur(Map<String, dynamic> json) {
    final code = json['code'];
    if (code is! String) throw const FormatException('code de métrique : texte attendu');
    final critere = _criteres[code];
    if (critere == null) return null;

    final statut = _parmi(_statutsFacteur, json['statut'], 'statut de $code');
    final valeurBrute = json['valeur'];
    if (valeurBrute != null && valeurBrute is! num) {
      throw FormatException('valeur de $code : nombre attendu');
    }
    final valeur = (valeurBrute as num?)?.toDouble();
    if ((statut == StatutFacteur.disponible) != (valeur != null)) {
      throw FormatException('$code : une valeur existe si et seulement si le critère est disponible');
    }
    if (valeur != null && (valeur < 0 || valeur > 100)) {
      throw FormatException('valeur de $code hors de [0, 100] : $valeur');
    }
    final observations = _entierOuNul(json['observations'], 'observations de $code');
    if (observations != null && observations < 0) {
      throw FormatException('observations de $code négatives : $observations');
    }

    return FacteurTrustScore(
      critere: critere,
      poids: _pourcentage(_entier(json['poids'], 'poids de $code'), 'poids de $code'),
      statut: statut,
      valeur: valeur,
      observations: observations,
    );
  }

  static Map<String, dynamic> _objet(Object? valeur, String nom) {
    if (valeur is Map<String, dynamic>) return valeur;
    throw FormatException('$nom : objet JSON attendu');
  }

  static T _parmi<T>(Map<String, T> valeurs, Object? brut, String nom) {
    final valeur = valeurs[brut];
    if (valeur == null) throw FormatException('$nom inconnu : $brut');
    return valeur;
  }

  static int _entier(Object? brut, String nom) {
    if (brut is int) return brut;
    throw FormatException('$nom : entier attendu, reçu $brut');
  }

  static int? _entierOuNul(Object? brut, String nom) => brut == null ? null : _entier(brut, nom);

  static int _pourcentage(int valeur, String nom) {
    if (valeur < 0 || valeur > 100) throw FormatException('$nom hors de [0, 100] : $valeur');
    return valeur;
  }
}
