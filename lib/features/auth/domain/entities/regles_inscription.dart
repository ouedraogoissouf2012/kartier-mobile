import 'role_inscription.dart';

/// Défaut d'une saisie du formulaire d'inscription.
enum DefautSaisie { obligatoire, tropCourt, tropLong, formatInvalide }

/// Règles de l'inscription, alignées sur le contrat du backend (branche main) :
/// `RegisterRequest` (`@NotBlank`, `@Size`, `@Email`) et les colonnes de la table `users`.
///
/// Le serveur reste l'autorité. Ces règles évitent un aller-retour voué au refus et
/// sont volontairement au moins aussi strictes que lui : toute saisie acceptée ici
/// l'est aussi par le backend.
abstract final class ReglesInscription {
  /// `nom` : `@Size(max = 100)` et colonne `users.nom`. Le backend n'a pas de champ prénom :
  /// il reçoit le nom complet.
  static const longueurMaxNomComplet = 100;

  /// Colonne `users.email` : au-delà, l'insertion échoue côté serveur (erreur 500).
  static const longueurMaxEmail = 150;

  /// Partie avant « @ » (RFC 5321), également bornée par `@Email`.
  static const longueurMaxPartieLocale = 64;

  /// `password` : `@Size(min = 6)`.
  static const longueurMinMotDePasse = 6;

  /// Numéro : 8 à 15 chiffres (E.164), « + » initial facultatif. Une fois normalisé, il tient
  /// toujours dans les 20 caractères de `@Size(max = 20)`.
  static const chiffresMinTelephone = 8;
  static const chiffresMaxTelephone = 15;

  static final _espaces = RegExp(r'\s+');
  static final _separateursTelephone = RegExp(r'[\s.\-()]');
  static final _telephone = RegExp('^\\+?[0-9]{$chiffresMinTelephone,$chiffresMaxTelephone}\$');

  // Sous-ensemble de ce qu'accepte `@Email` (Hibernate Validator) : atomes séparés par des
  // points dans la partie locale ; domaine en étiquettes ASCII (sans tiret en bordure) avec
  // une extension alphabétique. « awa@example », accepté par Hibernate, est refusé ici :
  // c'est presque toujours une faute de frappe.
  static const _atome = r"[A-Za-z0-9!#$%&'*+/=?^_`{|}~\u0080-￿-]+";
  static final _partieLocale = RegExp('^$_atome(\\.$_atome)*\$');
  static final _domaine = RegExp(r'^([A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)+[A-Za-z]{2,63}$');

  /// Prénom ou nom sans espaces en bordure, espaces internes réduits à un seul.
  static String nettoyerNom(String saisie) => saisie.trim().replaceAll(_espaces, ' ');

  /// Nom complet envoyé au backend : prénom et nom nettoyés, séparés par une espace.
  static String nomComplet(String prenom, String nom) =>
      [nettoyerNom(prenom), nettoyerNom(nom)].where((partie) => partie.isNotEmpty).join(' ');

  static String nettoyerEmail(String saisie) => saisie.trim();

  /// Numéro sans séparateurs (espaces, points, tirets, parenthèses), ou `null` si rien
  /// n'est saisi : le téléphone est facultatif.
  static String? normaliserTelephone(String? saisie) {
    if (saisie == null) return null;
    final numero = saisie.replaceAll(_separateursTelephone, '');
    return numero.isEmpty ? null : numero;
  }

  static DefautSaisie? verifierPrenom(String saisie) =>
      nettoyerNom(saisie).isEmpty ? DefautSaisie.obligatoire : null;

  /// Vérifie le nom, puis la longueur du nom complet qu'il formera avec [prenom].
  static DefautSaisie? verifierNom(String saisie, {required String prenom}) {
    if (nettoyerNom(saisie).isEmpty) return DefautSaisie.obligatoire;
    if (nomComplet(prenom, saisie).length > longueurMaxNomComplet) return DefautSaisie.tropLong;
    return null;
  }

  static DefautSaisie? verifierEmail(String saisie) {
    final email = nettoyerEmail(saisie);
    if (email.isEmpty) return DefautSaisie.obligatoire;
    if (email.length > longueurMaxEmail) return DefautSaisie.tropLong;
    return _formatEmailValide(email) ? null : DefautSaisie.formatInvalide;
  }

  static DefautSaisie? verifierTelephone(String? saisie) {
    final numero = normaliserTelephone(saisie);
    if (numero == null) return null;
    return _telephone.hasMatch(numero) ? null : DefautSaisie.formatInvalide;
  }

  /// Le mot de passe n'est jamais nettoyé : ses espaces comptent. Il ne peut pas pour autant
  /// n'être fait que d'espaces (`@NotBlank`).
  static DefautSaisie? verifierMotDePasse(String saisie) {
    if (saisie.trim().isEmpty) return DefautSaisie.obligatoire;
    if (saisie.length < longueurMinMotDePasse) return DefautSaisie.tropCourt;
    return null;
  }

  static DefautSaisie? verifierRole(RoleInscription? role) =>
      role == null ? DefautSaisie.obligatoire : null;

  /// Une partie locale vide ou un second « @ » sont refusés par les expressions elles-mêmes
  /// (« @ » n'appartient à aucune des deux).
  static bool _formatEmailValide(String email) {
    final arobase = email.indexOf('@');
    if (arobase < 0) return false;
    final partieLocale = email.substring(0, arobase);
    return partieLocale.length <= longueurMaxPartieLocale &&
        _partieLocale.hasMatch(partieLocale) &&
        _domaine.hasMatch(email.substring(arobase + 1));
  }
}
