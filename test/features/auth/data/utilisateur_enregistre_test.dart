import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/auth/data/models/utilisateur_enregistre.dart';
import 'package:kartier_mobile/features/auth/domain/entities/user.dart';

void main() {
  for (final role in UserRole.values) {
    test('aller-retour fidèle (rôle $role)', () {
      final utilisateur = User(id: 'u-1', nom: 'Awa Koné', email: 'awa@example.com', role: role);

      final relu = UtilisateurEnregistre.depuisJson(UtilisateurEnregistre.versJson(utilisateur))!;

      expect((relu.id, relu.nom, relu.email, relu.role), ('u-1', 'Awa Koné', 'awa@example.com', role));
    });
  }

  test('ne garde que l’identifiant, le nom, l’email et le rôle', () {
    const utilisateur = User(
      id: 'u-1',
      nom: 'Awa Koné',
      email: 'awa@example.com',
      telephone: '0700000000',
      role: UserRole.client,
      photoUrl: 'https://exemple.test/p.jpg',
    );

    expect((jsonDecode(UtilisateurEnregistre.versJson(utilisateur)) as Map).keys.toSet(), {'id', 'nom', 'email', 'role'});
  });

  for (final (cas, brut) in <(String, String?)>[
    ('absent', null),
    ('texte non JSON', 'pas du json'),
    ('pas un objet', '[1]'),
    ('identifiant absent', '{"nom":"A","email":"a@b.c","role":"client"}'),
    ('identifiant vide', '{"id":"","nom":"A","email":"a@b.c","role":"client"}'),
    ('rôle inconnu', '{"id":"u","nom":"A","email":"a@b.c","role":"superAdmin"}'),
    ('email d’un autre type', '{"id":"u","nom":"A","email":3,"role":"client"}'),
  ]) {
    test('$cas : null (la session ne se rouvre simplement pas hors ligne)', () {
      expect(UtilisateurEnregistre.depuisJson(brut), isNull);
    });
  }
}
