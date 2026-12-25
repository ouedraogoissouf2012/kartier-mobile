import 'dart:async';

import 'package:kartier_mobile/features/auth/domain/entities/user.dart';
import 'package:kartier_mobile/features/auth/domain/repositories/auth_repository.dart';

const utilisateurPrestataire = User(
  id: 'u-presta-1',
  nom: 'Awa Koné',
  email: 'awa@example.com',
  role: UserRole.prestataire,
);

/// Substitut en mémoire d'[AuthRepository] : il garde le jeton comme le ferait
/// le stockage sécurisé, enregistre chaque appel et lève sur demande les
/// erreurs que le vrai repository propage.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.jetonStocke, this.utilisateurCourant});

  /// Jeton présent « en stockage sécurisé ».
  String? jetonStocke;

  /// Utilisateur renvoyé par [getCurrentUser].
  User? utilisateurCourant;

  /// Réponse du serveur en cas de connexion ou d'inscription réussie.
  ({String token, User user}) reponseServeur =
      (token: 'jeton-serveur', user: utilisateurPrestataire);

  Object? erreurLogin;
  Object? erreurRegister;
  Object? erreurUtilisateurCourant;

  /// Si non nul, [login] attend ce signal avant de répondre (requête en cours).
  Completer<void>? connexionRetenue;

  final List<({String email, String password})> connexions = [];
  final List<({String nom, String email, String telephone, String password, UserRole role})>
      inscriptions = [];
  int nbDeconnexions = 0;
  int nbLecturesUtilisateur = 0;

  @override
  Future<({String token, User user})> login({
    required String email,
    required String password,
  }) async {
    connexions.add((email: email, password: password));
    if (connexionRetenue != null) await connexionRetenue!.future;
    final erreur = erreurLogin;
    if (erreur != null) throw erreur;
    jetonStocke = reponseServeur.token;
    return reponseServeur;
  }

  @override
  Future<({String token, User user})> register({
    required String nom,
    required String email,
    required String telephone,
    required String password,
    required UserRole role,
  }) async {
    inscriptions.add(
      (nom: nom, email: email, telephone: telephone, password: password, role: role),
    );
    final erreur = erreurRegister;
    if (erreur != null) throw erreur;
    jetonStocke = reponseServeur.token;
    return reponseServeur;
  }

  @override
  Future<void> logout() async {
    nbDeconnexions++;
    jetonStocke = null;
  }

  @override
  Future<String?> getToken() async => jetonStocke;

  @override
  Future<User?> getCurrentUser() async {
    nbLecturesUtilisateur++;
    final erreur = erreurUtilisateurCourant;
    if (erreur != null) throw erreur;
    return utilisateurCourant;
  }
}
