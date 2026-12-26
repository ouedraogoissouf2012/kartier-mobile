import 'package:flutter/widgets.dart' show StringCharacters;

/// Textes dérivés du profil, présentés à l'utilisateur.
abstract final class FormatageProfil {
  /// Initiales de l'avatar : première lettre des deux premiers mots (une lettre accentuée
  /// composée reste entière) ; « ? » si le nom est vide.
  static String initialesDe(String nom) {
    final mots = nom.trim().split(RegExp(r'\s+')).where((mot) => mot.isNotEmpty);
    if (mots.isEmpty) return '?';
    return mots.take(2).map((mot) => mot.characters.first.toUpperCase()).join();
  }

  /// Note sur 5 au dixième, virgule décimale : 4,25 → « 4,3 ».
  static String note(double valeur) {
    final dixiemes = (valeur * 10).round();
    return '${dixiemes ~/ 10},${dixiemes % 10}';
  }

  /// Note moyenne et nombre d'avis révélés, ou leur absence : jamais de note sans avis.
  static String resumeAvis({required double? noteMoyenne, required int nbEvaluations}) {
    if (noteMoyenne == null || nbEvaluations == 0) return 'Pas encore d’avis';
    return '${note(noteMoyenne)} · $nbEvaluations avis';
  }
}
