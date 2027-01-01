import 'dart:async';

import 'package:kartier_mobile/features/auth/domain/entities/demande_inscription.dart';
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

  /// Utilisateur enregistré à la dernière connexion (session hors ligne, #15).
  User? utilisateurEnregistre;
  Object? erreurUtilisateurEnregistre;

  /// Réponse du serveur en cas de connexion ou d'inscription réussie.
  ({String token, User user}) reponseServeur =
      (token: 'jeton-serveur', user: utilisateurPrestataire);

  Object? erreurLogin;
  Object? erreurRegister;
  Object? erreurUtilisateurCourant;

  /// Si non nul, [login] attend ce signal avant de répondre (requête en cours).
  Completer<void>? connexionRetenue;

  /// Si non nul, [register] attend ce signal avant de répondre (requête en cours).
  Completer<void>? inscriptionRetenue;

  final List<({String email, String password})> connexions = [];
  final List<DemandeInscription> inscriptions = [];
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
  Future<({String token, User user})> register(DemandeInscription demande) async {
    inscriptions.add(demande);
    if (inscriptionRetenue != null) await inscriptionRetenue!.future;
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

  @override
  Future<User?> getUtilisateurEnregistre() async {
    final erreur = erreurUtilisateurEnregistre;
    if (erreur != null) throw erreur;
    return utilisateurEnregistre;
  }
}
