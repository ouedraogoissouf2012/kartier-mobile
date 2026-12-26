/// Décodage de `GET /notifications/count` (kartier-backend) : `{"nonLues": n}`, n entier positif
/// ou nul. Toute autre forme lève une [FormatException].
abstract final class CompteurNonLuesModel {
  static int depuisJson(Object? corps) {
    if (corps is! Map<String, dynamic>) throw const FormatException('compteur : objet JSON attendu');
    final nonLues = corps['nonLues'];
    if (nonLues is! int || nonLues < 0) {
      throw FormatException('nonLues : entier positif ou nul attendu, reçu $nonLues');
    }
    return nonLues;
  }
}
