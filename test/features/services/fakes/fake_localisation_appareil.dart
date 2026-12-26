import 'dart:async';

import 'package:kartier_mobile/features/services/domain/entities/position_appareil.dart';
import 'package:kartier_mobile/features/services/domain/services/localisation_appareil.dart';

/// Position à Cocody (Abidjan), celle que [FakeLocalisationAppareil] rend par défaut.
const positionCocody = PositionAppareil(latitude: 5.3484, longitude: -4.0305);

/// Localisation en mémoire : chaque demande consomme la prochaine réponse programmée (position,
/// erreur ou [Completer]) ; sans réponse programmée, [positionParDefaut].
class FakeLocalisationAppareil implements LocalisationAppareil {
  FakeLocalisationAppareil({this.positionParDefaut = positionCocody});

  final PositionAppareil positionParDefaut;
  final List<Object> _reponses = [];
  int demandes = 0;

  void echouer(Object erreur) => _reponses.add(_Erreur(erreur));

  Completer<PositionAppareil> retenir() {
    final completer = Completer<PositionAppareil>();
    _reponses.add(completer);
    return completer;
  }

  @override
  Future<PositionAppareil> positionActuelle() async {
    demandes++;
    if (_reponses.isEmpty) return positionParDefaut;
    final reponse = _reponses.removeAt(0);
    if (reponse is _Erreur) throw reponse.erreur;
    return (reponse as Completer<PositionAppareil>).future;
  }
}

class _Erreur {
  const _Erreur(this.erreur);

  final Object erreur;
}
