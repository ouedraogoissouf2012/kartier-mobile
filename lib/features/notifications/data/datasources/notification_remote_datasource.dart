import 'package:dio/dio.dart';

/// Échanges avec `NotificationController` (kartier-backend, `/api/v1/notifications`). Les corps
/// sont rendus bruts : leur décodage et leur validation reviennent aux modèles.
class NotificationRemoteDatasource {
  const NotificationRemoteDatasource(this._dio);

  final Dio _dio;

  /// Corps de `GET /notifications` : liste de `NotificationResponse`.
  Future<Object?> getNotifications() async => (await _dio.get<Object?>('/notifications')).data;

  /// Corps de `GET /notifications/count` : `{"nonLues": n}`.
  Future<Object?> getNombreNonLues() async => (await _dio.get<Object?>('/notifications/count')).data;

  /// `PUT /notifications/lire-toutes` : 204, sans corps.
  Future<void> marquerToutesLues() async {
    await _dio.put<void>('/notifications/lire-toutes');
  }
}
