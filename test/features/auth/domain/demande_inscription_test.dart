import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/auth/domain/entities/demande_inscription.dart';
import 'package:kartier_mobile/features/auth/domain/entities/role_inscription.dart';
import 'package:kartier_mobile/features/auth/domain/entities/user.dart';

void main() {
  group('RoleInscription', () {
    test('seuls client et prestataire peuvent être choisis : jamais administrateur (#20)', () {
      expect(RoleInscription.values, [RoleInscription.client, RoleInscription.prestataire]);
    });

    test('chaque rôle d’inscription correspond au rôle utilisateur du même nom', () {
      expect(RoleInscription.client.role, UserRole.client);
      expect(RoleInscription.prestataire.role, UserRole.prestataire);
    });
  });

  group('DemandeInscription', () {
    DemandeInscription demande({
      String prenom = 'Awa',
      String nom = 'Koné',
      String email = 'awa@example.com',
      String? telephone = '0700000000',
      String motDePasse = 'mot-de-passe-test',
      RoleInscription role = RoleInscription.client,
    }) =>
        DemandeInscription(
          prenom: prenom,
          nom: nom,
          email: email,
          telephone: telephone,
          motDePasse: motDePasse,
          role: role,
        );

    test('nettoie prénom, nom et email saisis', () {
      final d = demande(prenom: '  Awa   Marie ', nom: ' Koné ', email: '  awa@example.com ');

      expect(d.prenom, 'Awa Marie');
      expect(d.nom, 'Koné');
      expect(d.email, 'awa@example.com');
    });

    test('nomComplet : le champ unique `nom` attendu par le backend', () {
      expect(demande(prenom: ' Awa ', nom: ' Koné  Traoré ').nomComplet, 'Awa Koné Traoré');
    });

    test('téléphone normalisé, et nul s’il est absent ou blanc', () {
      expect(demande(telephone: '+225 07 00 00 00 00').telephone, '+2250700000000');
      expect(demande(telephone: null).telephone, isNull);
      expect(demande(telephone: '   ').telephone, isNull);
    });

    test('le mot de passe est transmis intact, espaces compris', () {
      expect(demande(motDePasse: ' mot de passe ').motDePasse, ' mot de passe ');
    });

    test('égalité par valeur, après nettoyage', () {
      expect(demande(prenom: ' Awa '), demande(prenom: 'Awa'));
      expect(demande(role: RoleInscription.client), isNot(demande(role: RoleInscription.prestataire)));
      expect(demande(motDePasse: 'abcdef'), isNot(demande(motDePasse: 'abcdeg')));
    });

    test('toString ne révèle jamais le mot de passe', () {
      final texte = demande(motDePasse: 'secret-tres-precis').toString();

      expect(texte, isNot(contains('secret-tres-precis')));
      expect(texte, contains('Awa'));
    });
  });
}
