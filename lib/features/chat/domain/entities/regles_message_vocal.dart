import 'echec_enregistrement.dart';

/// Règles d'un message vocal. Les bornes sont celles du serveur (kartier-backend #12,
/// `EnregistrementVocal`) : l'application les applique avant l'envoi pour épargner un aller-retour voué à
/// l'échec, mais le serveur reste seul juge (il mesure lui-même la durée dans le fichier).
abstract final class ReglesMessageVocal {
  /// Durée maximale annoncée par le serveur (`DUREE_MAX`) : l'enregistrement s'arrête de lui-même. Le
  /// serveur tolère 0,5 s de plus pour le remplissage des encodeurs et l'imprécision du minuteur.
  static const dureeMax = Duration(seconds: 60);

  /// En deçà, l'enregistrement est tenu pour un appui involontaire et n'est pas proposé à l'envoi.
  /// Règle propre à l'application (le serveur accepte tout fichier d'au moins un échantillon).
  static const dureeMin = Duration(seconds: 1);

  /// 2 Mio (`TAILLE_MAX_OCTETS`), bornes incluses comme sur le serveur.
  static const tailleMaxOctets = 2 * 1024 * 1024;

  /// L'échec qui empêche de proposer cet enregistrement à l'envoi, ou `null` s'il peut partir. Un fichier
  /// vide l'emporte sur tout, puis un enregistrement trop court (appui involontaire), puis la taille.
  static EchecEnregistrement? controler({required Duration duree, required int taille}) {
    if (taille <= 0) return const EnregistrementVide();
    if (duree < dureeMin) return const EnregistrementTropCourt();
    if (taille > tailleMaxOctets) return EnregistrementTropVolumineux(taille);
    return null;
  }
}
