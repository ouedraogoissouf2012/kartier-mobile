import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/auth/domain/entities/role_inscription.dart';
import 'package:kartier_mobile/features/auth/presentation/viewmodels/validateurs_inscription.dart';

// Les règles elles-mêmes sont testées dans regles_inscription_test.dart ; ici, on vérifie
// que chaque défaut aboutit au bon message, et qu'une saisie valide n'en produit aucun.

void main() {
  test('prénom', () {
    expect(ValidateursInscription.prenom(null), 'Indiquez votre prénom');
    expect(ValidateursInscription.prenom('  '), 'Indiquez votre prénom');
    expect(ValidateursInscription.prenom('Awa'), isNull);
  });

  test('nom : obligatoire, puis longueur du nom complet', () {
    expect(ValidateursInscription.nom(null, prenom: 'Awa'), 'Indiquez votre nom');
    expect(ValidateursInscription.nom(' ', prenom: 'Awa'), 'Indiquez votre nom');
    expect(
      ValidateursInscription.nom('K' * 97, prenom: 'Awa'),
      'Prénom et nom : 100 caractères au maximum',
    );
    expect(ValidateursInscription.nom('Koné', prenom: 'Awa'), isNull);
  });

  test('email', () {
    expect(ValidateursInscription.email(null), 'Indiquez votre adresse email');
    expect(ValidateursInscription.email(''), 'Indiquez votre adresse email');
    expect(ValidateursInscription.email('awa.example.com'), 'Adresse email invalide (ex. nom@exemple.com)');
    expect(
      ValidateursInscription.email('${'a' * 64}@${'d' * 63}.${'e' * 20}.com'),
      'Adresse email trop longue (150 caractères maximum)',
    );
    expect(ValidateursInscription.email(' awa@example.com '), isNull);
  });

  test('téléphone : facultatif, mais vérifié s’il est saisi', () {
    expect(ValidateursInscription.telephone(null), isNull);
    expect(ValidateursInscription.telephone(''), isNull);
    expect(
      ValidateursInscription.telephone('07 00'),
      'Numéro invalide : 8 à 15 chiffres, « + » accepté au début',
    );
    expect(ValidateursInscription.telephone('+225 07 00 00 00 00'), isNull);
  });

  test('mot de passe', () {
    expect(ValidateursInscription.motDePasse(null), 'Choisissez un mot de passe');
    expect(ValidateursInscription.motDePasse('      '), 'Choisissez un mot de passe');
    expect(ValidateursInscription.motDePasse('abcde'), '6 caractères minimum');
    expect(ValidateursInscription.motDePasse('abcdef'), isNull);
  });

  test('rôle', () {
    expect(ValidateursInscription.role(null), 'Choisissez votre profil');
    expect(ValidateursInscription.role(RoleInscription.client), isNull);
    expect(ValidateursInscription.role(RoleInscription.prestataire), isNull);
  });
}
