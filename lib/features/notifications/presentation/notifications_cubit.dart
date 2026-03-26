import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/network/api_client.dart';
import '../data/notification_model.dart';

class NotificationsState {
  final List<NotificationModel> notifications;
  final int nonLues;
  final bool loading;

  const NotificationsState({
    this.notifications = const [],
    this.nonLues = 0,
    this.loading = false,
  });

  NotificationsState copyWith({
    List<NotificationModel>? notifications,
    int? nonLues,
    bool? loading,
  }) {
    return NotificationsState(
      notifications: notifications ?? this.notifications,
      nonLues: nonLues ?? this.nonLues,
      loading: loading ?? this.loading,
    );
  }
}

class NotificationsCubit extends Cubit<NotificationsState> {
  final ApiClient _api;

  NotificationsCubit(this._api) : super(const NotificationsState());

  Future<void> charger() async {
    emit(state.copyWith(loading: true));
    try {
      final countRes = await _api.dio.get('/notifications/count');
      final nonLues = (countRes.data['nonLues'] as num?)?.toInt() ?? 0;

      final listRes = await _api.dio.get('/notifications');
      final notifications = (listRes.data as List)
          .map((j) => NotificationModel.fromJson(j as Map<String, dynamic>))
          .toList();

      emit(state.copyWith(
        notifications: notifications,
        nonLues: nonLues,
        loading: false,
      ));
    } catch (_) {
      emit(state.copyWith(loading: false));
    }
  }

  Future<void> lireTout() async {
    try {
      await _api.dio.put('/notifications/lire-toutes');
      emit(state.copyWith(
        nonLues: 0,
        notifications: state.notifications
            .map((n) => NotificationModel(
                  id: n.id,
                  titre: n.titre,
                  message: n.message,
                  lue: true,
                  createdAt: n.createdAt,
                ))
            .toList(),
      ));
    } catch (_) {}
  }
}
