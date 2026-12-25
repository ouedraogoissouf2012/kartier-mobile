import '../../domain/entities/regles_inscription.dart';
import '../../domain/entities/role_inscription.dart';

/// Validateurs du formulaire d'inscription : appliquent les [ReglesInscription] du domaine
/// et les traduisent en messages. Signature compatible avec `FormField.validator`.
abstract final class ValidateursInscription {
  static String? prenom(String? saisie) => switch (ReglesInscription.verifierPrenom(saisie ?? '')) {
        null => null,
        _ => 'Indiquez votre prénom',
      };

  /// [prenom] : valeur courante du champ prénom, pour borner la longueur du nom complet.
  static String? nom(String? saisie, {required String prenom}) =>
      switch (ReglesInscription.verifierNom(saisie ?? '', prenom: prenom)) {
        null => null,
        DefautSaisie.tropLong =>
          'Prénom et nom : ${ReglesInscription.longueurMaxNomComplet} caractères au maximum',
        _ => 'Indiquez votre nom',
      };

  static String? email(String? saisie) => switch (ReglesInscription.verifierEmail(saisie ?? '')) {
        null => null,
        DefautSaisie.obligatoire => 'Indiquez votre adresse email',
        DefautSaisie.tropLong =>
          'Adresse email trop longue (${ReglesInscription.longueurMaxEmail} caractères maximum)',
        _ => 'Adresse email invalide (ex. nom@exemple.com)',
      };

  static String? telephone(String? saisie) => switch (ReglesInscription.verifierTelephone(saisie)) {
        null => null,
        _ => 'Numéro invalide : ${ReglesInscription.chiffresMinTelephone} à '
            '${ReglesInscription.chiffresMaxTelephone} chiffres, « + » accepté au début',
      };

  static String? motDePasse(String? saisie) =>
      switch (ReglesInscription.verifierMotDePasse(saisie ?? '')) {
        null => null,
        DefautSaisie.tropCourt => '${ReglesInscription.longueurMinMotDePasse} caractères minimum',
        _ => 'Choisissez un mot de passe',
      };

  static String? role(RoleInscription? role) => switch (ReglesInscription.verifierRole(role)) {
        null => null,
        _ => 'Choisissez votre profil',
      };
}
