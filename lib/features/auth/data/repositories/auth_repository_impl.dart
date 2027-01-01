import 'dart:developer' as developer;

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../../core/hors_ligne/donnees_locales.dart';
import '../../../../core/network/failure_depuis_dio.dart';
import '../../domain/entities/demande_inscription.dart';
import '../../domain/entities/user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_datasource.dart';
import '../models/auth_response_model.dart';
import '../models/utilisateur_enregistre.dart';
import '../../../../core/constants/app_constants.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDatasource _remote;
  final FlutterSecureStorage _storage;
  final DonneesLocales _donneesLocales;

  const AuthRepositoryImpl(this._remote, this._storage, {required DonneesLocales donneesLocales})
      : _donneesLocales = donneesLocales;

  @override
  Future<({String token, User user})> login({
    required String email,
    required String password,
  }) async {
    final model = await _remote.login(email: email, password: password);
    return _ouvrirSession(model);
  }

  @override
  Future<({String token, User user})> register(DemandeInscription demande) async {
    final model = await _remote.register(demande);
    return _ouvrirSession(model);
  }

  /// Les données locales d'un autre compte (session précédente non fermée) sont effacées AVANT
  /// d'enregistrer le jeton : la connexion échoue plutôt que de laisser lire celles d'autrui.
  Future<({String token, User user})> _ouvrirSession(AuthResponseModel model) async {
    final utilisateur = model.toUser();
    await _donneesLocales.reserverA(utilisateur.id);
    await _storage.write(key: AppConstants.tokenKey, value: model.token);
    await _storage.write(key: AppConstants.userKey, value: UtilisateurEnregistre.versJson(utilisateur));
    return (token: model.token, user: utilisateur);
  }

  @override
  Future<void> logout() async {
    try {
      await _donneesLocales.purger();
    } catch (erreur, pile) {
      // La déconnexion aboutit quand même ; le prochain compte différent purgera de nouveau.
      developer.log('données locales non purgées à la déconnexion',
          name: 'kartier.hors_ligne', level: 1000, error: erreur, stackTrace: pile);
    }
    await _storage.delete(key: AppConstants.tokenKey);
    await _storage.delete(key: AppConstants.userKey);
  }

  @override
  Future<String?> getToken() {
    return _storage.read(key: AppConstants.tokenKey);
  }

  @override
  Future<User?> getCurrentUser() async {
    final AuthResponseModel model;
    try {
      model = await _remote.getCurrentUser();
    } on DioException catch (erreur) {
      throw failureDepuisDio(erreur);
    }
    return model.toUser();
  }

  @override
  Future<User?> getUtilisateurEnregistre() async =>
      UtilisateurEnregistre.depuisJson(await _storage.read(key: AppConstants.userKey));
}
