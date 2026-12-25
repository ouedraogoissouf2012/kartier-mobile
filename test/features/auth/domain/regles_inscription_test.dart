import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/auth/domain/entities/regles_inscription.dart';
import 'package:kartier_mobile/features/auth/domain/entities/role_inscription.dart';

// Les bornes testées ici reproduisent le contrat du backend (branche main) :
// RegisterRequest (@NotBlank, @Size, @Email) et les colonnes de la table `users`.

void main() {
  group('nom et prénom', () {
    test('nettoyerNom retire les espaces en bordure et réduit les espaces internes', () {
      expect(ReglesInscription.nettoyerNom('  Awa   Marie \t '), 'Awa Marie');
    });

    test('nomComplet joint prénom et nom nettoyés par une seule espace', () {
      expect(ReglesInscription.nomComplet('  Awa ', ' Koné  Traoré '), 'Awa Koné Traoré');
    });

    test('nomComplet ignore une partie vide au lieu de produire une espace parasite', () {
      expect(ReglesInscription.nomComplet('', 'Koné'), 'Koné');
      expect(ReglesInscription.nomComplet('Awa', '  '), 'Awa');
    });

    test('prénom vide ou blanc : obligatoire', () {
      expect(ReglesInscription.verifierPrenom(''), DefautSaisie.obligatoire);
      expect(ReglesInscription.verifierPrenom('   '), DefautSaisie.obligatoire);
      expect(ReglesInscription.verifierPrenom('A'), isNull);
    });

    test('nom vide ou blanc : obligatoire', () {
      expect(ReglesInscription.verifierNom('', prenom: 'Awa'), DefautSaisie.obligatoire);
      expect(ReglesInscription.verifierNom(' \t', prenom: 'Awa'), DefautSaisie.obligatoire);
      expect(ReglesInscription.verifierNom('K', prenom: 'Awa'), isNull);
    });

    test('nom complet de 100 caractères accepté, 101 refusé (@Size(max = 100))', () {
      const prenom = 'Awa'; // 3 + 1 espace
      final nom96 = 'K' * 96;
      final nom97 = 'K' * 97;

      expect(ReglesInscription.nomComplet(prenom, nom96).length, 100);
      expect(ReglesInscription.verifierNom(nom96, prenom: prenom), isNull);
      expect(ReglesInscription.verifierNom(nom97, prenom: prenom), DefautSaisie.tropLong);
    });

    test('la longueur maximale se mesure sur le nom complet nettoyé, pas sur la saisie brute', () {
      final nom96 = 'K' * 96;

      expect(ReglesInscription.verifierNom('   $nom96   ', prenom: '  Awa  '), isNull);
    });
  });

  group('email', () {
    test('vide ou blanc : obligatoire', () {
      expect(ReglesInscription.verifierEmail(''), DefautSaisie.obligatoire);
      expect(ReglesInscription.verifierEmail('   '), DefautSaisie.obligatoire);
    });

    test('nettoyerEmail retire les espaces en bordure sans changer la casse', () {
      expect(ReglesInscription.nettoyerEmail('  Awa.Kone@Example.ci '), 'Awa.Kone@Example.ci');
    });

    for (final valide in [
      'awa@example.com',
      'awa.kone@example.ci',
      'awa+kartier@mail.example.co',
      "o'brien@example.com",
      'élodie@example.fr',
      'a@b-c.example.com',
      '  awa@example.com  ',
    ]) {
      test('format accepté : « $valide »', () {
        expect(ReglesInscription.verifierEmail(valide), isNull);
      });
    }

    for (final invalide in [
      'awa.example.com',
      'awa@',
      '@example.com',
      'awa@example',
      'awa@@example.com',
      'awa@ex@ample.com',
      'awa kone@example.com',
      'awa@exa mple.com',
      '.awa@example.com',
      'awa.@example.com',
      'awa..kone@example.com',
      'awa@-example.com',
      'awa@example-.com',
      'awa@example..com',
      'awa@example.c',
      'awa@example.123',
    ]) {
      test('format refusé : « $invalide »', () {
        expect(ReglesInscription.verifierEmail(invalide), DefautSaisie.formatInvalide);
      });
    }

    test('partie locale de 64 caractères acceptée, 65 refusée', () {
      expect(ReglesInscription.verifierEmail('${'a' * 64}@example.com'), isNull);
      expect(ReglesInscription.verifierEmail('${'a' * 65}@example.com'), DefautSaisie.formatInvalide);
    });

    test('150 caractères acceptés, 151 refusés (colonne users.email)', () {
      // 'a' * 60 + '@' + domaine de 89 caractères = 150.
      final domaine149 = '${'d' * 60}.${'e' * 24}.com'; // 60 + 1 + 24 + 4 = 89
      final email150 = '${'a' * 60}@$domaine149';
      final email151 = '${'a' * 61}@$domaine149';

      expect(email150.length, 150);
      expect(ReglesInscription.verifierEmail(email150), isNull);
      expect(email151.length, 151);
      expect(ReglesInscription.verifierEmail(email151), DefautSaisie.tropLong);
    });
  });

  group('téléphone (facultatif)', () {
    test('absent ou blanc : aucune erreur et valeur normalisée nulle', () {
      expect(ReglesInscription.verifierTelephone(null), isNull);
      expect(ReglesInscription.verifierTelephone(''), isNull);
      expect(ReglesInscription.verifierTelephone('   '), isNull);
      expect(ReglesInscription.normaliserTelephone(null), isNull);
      expect(ReglesInscription.normaliserTelephone('  '), isNull);
    });

    test('normaliserTelephone retire espaces, points, tirets et parenthèses', () {
      expect(ReglesInscription.normaliserTelephone('+225 07 00 00 00 00'), '+2250700000000');
      expect(ReglesInscription.normaliserTelephone('(07) 00-00.00 00'), '0700000000');
      // Espace insécable et espace fine insécable, insérées par certains claviers.
      expect(ReglesInscription.normaliserTelephone('07 00 00 00 00'), '0700000000');
    });

    test('8 à 15 chiffres acceptés, « + » initial facultatif', () {
      expect(ReglesInscription.verifierTelephone('12345678'), isNull);
      expect(ReglesInscription.verifierTelephone('+123456789012345'), isNull);
      expect(ReglesInscription.verifierTelephone('+225 07 00 00 00 00'), isNull);
    });

    test('moins de 8 ou plus de 15 chiffres : format invalide', () {
      expect(ReglesInscription.verifierTelephone('1234567'), DefautSaisie.formatInvalide);
      expect(ReglesInscription.verifierTelephone('+1234567890123456'), DefautSaisie.formatInvalide);
    });

    test('lettres, « + » ailleurs qu’au début ou caractères étrangers : format invalide', () {
      expect(ReglesInscription.verifierTelephone('07 00 00 00 0A'), DefautSaisie.formatInvalide);
      expect(ReglesInscription.verifierTelephone('07+0000000000'), DefautSaisie.formatInvalide);
      expect(ReglesInscription.verifierTelephone('++22507000000'), DefautSaisie.formatInvalide);
      expect(ReglesInscription.verifierTelephone('07/00/00/00/00'), DefautSaisie.formatInvalide);
    });

    test('tout numéro accepté tient dans les 20 caractères du backend (@Size(max = 20))', () {
      final normalise = ReglesInscription.normaliserTelephone('+123 456 789 012 345')!;

      expect(ReglesInscription.verifierTelephone(normalise), isNull);
      expect(normalise.length, lessThanOrEqualTo(20));
    });
  });

  group('mot de passe', () {
    test('vide : obligatoire', () {
      expect(ReglesInscription.verifierMotDePasse(''), DefautSaisie.obligatoire);
    });

    test('uniquement des espaces, même 6 ou plus : obligatoire (@NotBlank côté serveur)', () {
      expect(ReglesInscription.verifierMotDePasse('      '), DefautSaisie.obligatoire);
      expect(ReglesInscription.verifierMotDePasse(' \t    \t '), DefautSaisie.obligatoire);
    });

    test('5 caractères refusés, 6 acceptés (@Size(min = 6))', () {
      expect(ReglesInscription.verifierMotDePasse('abcde'), DefautSaisie.tropCourt);
      expect(ReglesInscription.verifierMotDePasse('abcdef'), isNull);
    });

    test('les espaces comptent dans la longueur : le mot de passe n’est jamais nettoyé', () {
      expect(ReglesInscription.verifierMotDePasse(' abc  '), isNull);
    });
  });

  group('rôle', () {
    test('aucun rôle choisi : obligatoire', () {
      expect(ReglesInscription.verifierRole(null), DefautSaisie.obligatoire);
    });

    test('client et prestataire acceptés', () {
      expect(ReglesInscription.verifierRole(RoleInscription.client), isNull);
      expect(ReglesInscription.verifierRole(RoleInscription.prestataire), isNull);
    });
  });
}
