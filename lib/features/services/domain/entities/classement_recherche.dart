import 'service_offert.dart';

/// Classement des résultats d'une recherche (#17).
///
/// L'ordre est celui du serveur : il classe les services par pertinence décroissante (score de
/// matching), puis, à pertinence égale, du plus proche au plus loin (kartier-backend #13,
/// `ClassementMatching`). L'application ne le refait jamais : elle n'a ni toutes les données ni la
/// formule, et deux écrans (mobile, web) doivent montrer le même ordre.
abstract final class ClassementRecherche {
  /// Nombre de résultats distingués « Meilleure correspondance » en tête de liste (#17).
  static const nombreMeilleuresCorrespondances = 3;

  /// Le résultat placé au rang [rang] (à partir de 1, dans l'ordre reçu du serveur) est-il l'une
  /// des meilleures correspondances de la recherche ?
  ///
  /// Seulement s'il porte une pertinence lisible : sans elle, rien ne prouve qu'il a été classé par
  /// pertinence (serveur d'avant #13, détail incohérent), et l'écran ne saurait pas l'expliquer.
  /// Le score lui-même n'est pas un seuil : la distinction dit « parmi les plus pertinents de cette
  /// recherche », pas « excellent dans l'absolu ».
  static bool estMeilleureCorrespondance(ServiceOffert service, {required int rang}) {
    if (rang < 1) throw RangeError.value(rang, 'rang', 'un rang commence à 1');
    return rang <= nombreMeilleuresCorrespondances && service.pertinence != null;
  }
}
