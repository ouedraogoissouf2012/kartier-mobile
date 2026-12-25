import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/auth/domain/entities/user.dart';
import 'package:kartier_mobile/features/auth/domain/usecases/login_usecase.dart';
import 'package:kartier_mobile/features/auth/domain/usecases/register_usecase.dart';

import '../../../helpers/erreurs_reseau.dart';
import '../fakes/fake_auth_repository.dart';

void main() {
  late FakeAuthRepository depot;

  setUp(() => depot = FakeAuthRepository());

  group('LoginUseCase', () {
    test('transmet email et mot de passe et renvoie la réponse du repository', () async {
      final resultat = await LoginUseCase(depot)
          .execute(email: 'awa@example.com', password: 'mot-de-passe-test');

      expect(depot.connexions, [(email: 'awa@example.com', password: 'mot-de-passe-test')]);
      expect(resultat.token, 'jeton-serveur');
      expect(resultat.user, same(utilisateurPrestataire));
    });

    test('propage l’erreur du repository sans la transformer', () async {
      final refus = erreurHttp(401, chemin: '/auth/login');
      depot.erreurLogin = refus;

      await expectLater(
        LoginUseCase(depot).execute(email: 'awa@example.com', password: 'faux'),
        throwsA(same(refus)),
      );
    });
  });

  group('RegisterUseCase', () {
    test('transmet tous les champs, rôle compris', () async {
      final resultat = await RegisterUseCase(depot).execute(
        nom: 'Awa Koné',
        email: 'awa@example.com',
        telephone: '0700000000',
        password: 'mot-de-passe-test',
        role: UserRole.prestataire,
      );

      expect(depot.inscriptions, [
        (
          nom: 'Awa Koné',
          email: 'awa@example.com',
          telephone: '0700000000',
          password: 'mot-de-passe-test',
          role: UserRole.prestataire,
        ),
      ]);
      expect(resultat.token, 'jeton-serveur');
    });

    test('propage l’erreur du repository sans la transformer', () async {
      depot.erreurRegister = erreurHttp(409, chemin: '/auth/register');

      await expectLater(
        RegisterUseCase(depot).execute(
          nom: 'Awa Koné',
          email: 'awa@example.com',
          telephone: '0700000000',
          password: 'mot-de-passe-test',
          role: UserRole.client,
        ),
        throwsA(
          isA<DioException>().having((e) => e.response?.statusCode, 'statut', 409),
        ),
      );
    });
  });
}
