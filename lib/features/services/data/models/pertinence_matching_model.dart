import '../../domain/entities/pertinence_matching.dart';

/// Décodage strict de la pertinence d'un résultat de `GET /services/search` : `scoreMatching` et
/// `detailMatching` de `ServiceTrouveResponse` (kartier-backend #13).
///
/// L'écran explique le classement par ce détail : il ne doit jamais présenter une explication
/// fausse ou incomplète. La réponse est donc validée plutôt que lue par transtypages, et toute
/// anomalie lève une [FormatException] :
/// - score : nombre de 0 à 100 ;
/// - détail : rayon fini et positif, Trust Score présent (`null` ou entier de 0 à 100), compteurs
///   entiers positifs ou nuls, liste de métriques ;
/// - métrique : code non vide, poids entier de 0 à 100, valeur de 0 à 100, statut MESUREE ou
///   NEUTRE ; chaque code une seule fois ; les quatre critères connus tous présents ;
/// - neutre : seul le Trust Score peut l'être, et il l'est si et seulement s'il n'est pas calculé.
///
/// Seule tolérance : une métrique au code inconnu (critère ajouté au serveur depuis cette version)
/// est gardée, sans nom, à sa place : ses points font partie du score, l'explication resterait
/// sinon incomplète.
///
/// Ni la formule ni l'ordre ne sont vérifiés : le serveur fait autorité sur les deux.
abstract final class PertinenceMatchingModel {
  static const _criteres = {
    'DISTANCE': CritereMatching.distance,
    'TRUST_SCORE': CritereMatching.trustScore,
    'DISPONIBILITE': CritereMatching.disponibilite,
    'HISTORIQUE': CritereMatching.historique,
  };

  static const _mesuree = 'MESUREE';
  static const _neutre = 'NEUTRE';

  /// La pertinence d'un résultat de recherche ; `null` s'il n'en porte pas (service publié,
  /// serveur d'avant #13) ou si elle est incohérente. Le résultat lui-même reste utilisable : la
  /// pertinence n'est qu'une explication, elle ne fait jamais échouer la recherche.
  static PertinenceMatching? lireDans(Map<String, dynamic> resultat) {
    try {
      return depuisJson(score: resultat['scoreMatching'], detail: resultat['detailMatching']);
    } on FormatException {
      return null;
    }
  }

  static PertinenceMatching depuisJson({required Object? score, required Object? detail}) {
    final json = _objet(detail, 'detailMatching');
    if (!json.containsKey('trustScore')) {
      throw const FormatException('detailMatching.trustScore absent (le serveur écrit null)');
    }
    final trustScore = _entierOuNul(json['trustScore'], 'trustScore');
    if (trustScore != null) _entre0Et100(trustScore, 'trustScore');

    final rayonKm = _nombreFini(json['rayonKm'], 'rayonKm');
    if (rayonKm <= 0) throw FormatException('rayonKm non positif : $rayonKm');

    return PertinenceMatching(
      score: _entre0Et100(_nombreFini(score, 'scoreMatching'), 'scoreMatching'),
      rayonKm: rayonKm,
      trustScore: trustScore,
      demandesEnCours: _compteur(json['demandesEnCours'], 'demandesEnCours'),
      collaborations: _compteur(json['collaborations'], 'collaborations'),
      mesures: _mesures(json['metriques'], trustScoreCalcule: trustScore != null),
    );
  }

  static List<MesureCritereMatching> _mesures(Object? brut, {required bool trustScoreCalcule}) {
    if (brut is! List) throw const FormatException('metriques : liste attendue');
    final codes = <String>{};
    final mesures = <MesureCritereMatching>[];
    for (final element in brut) {
      final json = _objet(element, 'métrique');
      final code = json['code'];
      if (code is! String || code.isEmpty) throw FormatException('code de métrique invalide : $code');
      if (!codes.add(code)) throw FormatException('métrique $code présente deux fois');
      mesures.add(_mesure(json, code, trustScoreCalcule: trustScoreCalcule));
    }
    final absents = _criteres.keys.where((code) => !codes.contains(code));
    if (absents.isNotEmpty) throw FormatException('métriques absentes : ${absents.join(', ')}');
    return mesures;
  }

  static MesureCritereMatching _mesure(
    Map<String, dynamic> json,
    String code, {
    required bool trustScoreCalcule,
  }) {
    final critere = _criteres[code];
    final statut = json['statut'];
    if (statut != _mesuree && statut != _neutre) throw FormatException('statut de $code inconnu : $statut');
    final neutre = statut == _neutre;
    switch (critere) {
      case CritereMatching.trustScore:
        if (neutre == trustScoreCalcule) {
          throw FormatException('TRUST_SCORE : neutre si et seulement si non calculé (statut $statut)');
        }
      case CritereMatching.distance || CritereMatching.disponibilite || CritereMatching.historique:
        if (neutre) throw FormatException('$code : jamais neutre');
      case null:
        break; // Critère inconnu : son statut est pris tel quel.
    }

    return MesureCritereMatching(
      critere: critere,
      poids: _entre0Et100(_entier(json['poids'], 'poids de $code'), 'poids de $code'),
      valeur: _entre0Et100(_nombreFini(json['valeur'], 'valeur de $code'), 'valeur de $code'),
      neutre: neutre,
    );
  }

  static Map<String, dynamic> _objet(Object? valeur, String nom) {
    if (valeur is Map<String, dynamic>) return valeur;
    throw FormatException('$nom : objet JSON attendu');
  }

  static int _entier(Object? brut, String nom) {
    if (brut is int) return brut;
    throw FormatException('$nom : entier attendu, reçu $brut');
  }

  static int? _entierOuNul(Object? brut, String nom) => brut == null ? null : _entier(brut, nom);

  static int _compteur(Object? brut, String nom) {
    final valeur = _entier(brut, nom);
    if (valeur < 0) throw FormatException('$nom négatif : $valeur');
    return valeur;
  }

  static double _nombreFini(Object? brut, String nom) {
    if (brut is num && brut.isFinite) return brut.toDouble();
    throw FormatException('$nom : nombre fini attendu, reçu $brut');
  }

  static T _entre0Et100<T extends num>(T valeur, String nom) {
    if (valeur < 0 || valeur > 100) throw FormatException('$nom hors de [0, 100] : $valeur');
    return valeur;
  }
}
