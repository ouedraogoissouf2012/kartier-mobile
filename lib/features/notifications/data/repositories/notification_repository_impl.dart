import 'package:dio/dio.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/failure_depuis_dio.dart';
import '../../domain/entities/notification_recue.dart';
import '../../domain/repositories/notification_repository.dart';
import '../datasources/notification_remote_datasource.dart';
import '../models/compteur_non_lues_model.dart';
import '../models/notification_recue_model.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  const NotificationRepositoryImpl(this._remote);

  final NotificationRemoteDatasource _remote;

  @override
  Future<List<NotificationRecue>> getNotifications() async =>
      _decoder(await _transporter(_remote.getNotifications), NotificationRecueModel.listeDepuisJson);

  @override
  Future<int> getNombreNonLues() async =>
      _decoder(await _transporter(_remote.getNombreNonLues), CompteurNonLuesModel.depuisJson);

  @override
  Future<void> marquerToutesLues() => _transporter(_remote.marquerToutesLues);

  /// Erreur de transport traduite en [Failure] typée.
  static Future<T> _transporter<T>(Future<T> Function() echange) async {
    try {
      return await echange();
    } on DioException catch (erreur) {
      throw failureDepuisDio(erreur);
    }
  }

  /// Réponse incohérente traduite en [ServerFailure] : jamais de donnée inventée.
  static T _decoder<T>(Object? corps, T Function(Object? corps) decodage) {
    try {
      return decodage(corps);
    } on FormatException catch (erreur) {
      throw ServerFailure('Notifications illisibles : ${erreur.message}');
    }
  }
}
