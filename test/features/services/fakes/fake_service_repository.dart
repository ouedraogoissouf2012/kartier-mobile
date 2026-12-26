import 'dart:async';

import 'package:kartier_mobile/features/services/domain/entities/service_offert.dart';
import 'package:kartier_mobile/features/services/domain/repositories/service_repository.dart';

/// Une recherche reçue par [FakeServiceRepository].
class RechercheRecue {
  const RechercheRecue(this.latitude, this.longitude, this.rayonKm, this.categorie);

  final double latitude;
  final double longitude;
  final double rayonKm;
  final CategorieService? categorie;

  @override
  String toString() => '($latitude, $longitude, $rayonKm km, ${categorie?.name})';
}

/// Dépôt des services en mémoire. Chaque recherche consomme la prochaine réponse programmée :
/// des résultats, une erreur, ou un [Completer] que le test complète quand il veut (réponses
/// tardives, page fermée pendant le chargement). Sans réponse programmée, la recherche échoue.
class FakeServiceRepository implements ServiceRepository {
  final List<RechercheRecue> recherches = [];
  final List<Object> _reponses = [];

  void repondre(List<ServiceOffert> services) => _reponses.add(services);

  void echouer(Object erreur) => _reponses.add(_Erreur(erreur));

  /// Réponse retenue : le test la libère par `complete` ou `completeError`.
  Completer<List<ServiceOffert>> retenir() {
    final completer = Completer<List<ServiceOffert>>();
    _reponses.add(completer);
    return completer;
  }

  @override
  Future<List<ServiceOffert>> searchNearby({
    required double latitude,
    required double longitude,
    double rayonKm = 5.0,
    CategorieService? categorie,
  }) async {
    recherches.add(RechercheRecue(latitude, longitude, rayonKm, categorie));
    if (_reponses.isEmpty) throw StateError('recherche imprévue');
    final reponse = _reponses.removeAt(0);
    if (reponse is _Erreur) throw reponse.erreur;
    if (reponse is Completer<List<ServiceOffert>>) return reponse.future;
    return reponse as List<ServiceOffert>;
  }

  @override
  Future<ServiceOffert> createService({
    required CategorieService categorie,
    required String titre,
    String? description,
    double? tarif,
  }) =>
      throw UnimplementedError('hors du périmètre de la recherche');
}

class _Erreur {
  const _Erreur(this.erreur);

  final Object erreur;
}
