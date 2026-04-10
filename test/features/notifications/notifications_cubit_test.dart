import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:kartier_mobile/core/network/api_client.dart';
import 'package:kartier_mobile/features/notifications/presentation/notifications_cubit.dart';

@GenerateMocks([ApiClient, Dio])
import 'notifications_cubit_test.mocks.dart';

// ── Helpers ──────────────────────────────────────────────────────────────────

Response<T> _ok<T>(T data, String path) => Response<T>(
      data: data,
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );

Map<String, dynamic> _notifJson({
  String id = 'n1',
  String titre = 'Demande acceptée',
  String message = 'Votre demande a été acceptée.',
  bool lue = false,
  String? createdAt,
}) =>
    {
      'id': id,
      'titre': titre,
      'message': message,
      'lue': lue,
      'createdAt': createdAt ?? DateTime.now().toIso8601String(),
    };

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  late MockApiClient mockApi;
  late MockDio mockDio;

  setUp(() {
    mockApi = MockApiClient();
    mockDio = MockDio();
    when(mockApi.dio).thenReturn(mockDio);
  });

  // ── FC-01 : charger() → liste vide ──────────────────────────────────────

  test('FC-01 : charger() avec liste vide → notifications=[], loading=false', () async {
    when(mockDio.get<dynamic>('/notifications/count')).thenAnswer(
      (_) async => _ok({'nonLues': 0}, '/notifications/count'),
    );
    when(mockDio.get<dynamic>('/notifications')).thenAnswer(
      (_) async => _ok(<dynamic>[], '/notifications'),
    );

    final cubit = NotificationsCubit(mockApi);
    await cubit.charger();

    expect(cubit.state.notifications, isEmpty);
    expect(cubit.state.loading, isFalse);
    expect(cubit.state.nonLues, 0);
  });

  // ── FC-02 : charger() → 1 notification non-lue ──────────────────────────

  test('FC-02 : charger() avec 1 notification non-lue → nonLues=1', () async {
    when(mockDio.get<dynamic>('/notifications/count')).thenAnswer(
      (_) async => _ok({'nonLues': 1}, '/notifications/count'),
    );
    when(mockDio.get<dynamic>('/notifications')).thenAnswer(
      (_) async => _ok([_notifJson(lue: false)], '/notifications'),
    );

    final cubit = NotificationsCubit(mockApi);
    await cubit.charger();

    expect(cubit.state.notifications.length, 1);
    expect(cubit.state.nonLues, 1);
    expect(cubit.state.notifications.first.lue, isFalse);
    expect(cubit.state.loading, isFalse);
  });

  // ── FC-03 : charger() → erreur réseau ────────────────────────────────────

  test('FC-03 : charger() avec erreur réseau → loading=false, liste inchangée', () async {
    when(mockDio.get<dynamic>('/notifications/count')).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/notifications/count'),
        type: DioExceptionType.connectionError,
      ),
    );

    final cubit = NotificationsCubit(mockApi);
    await cubit.charger();

    expect(cubit.state.loading, isFalse);
    expect(cubit.state.notifications, isEmpty);
  });

  // ── FC-04 : lireTout() → nonLues=0, toutes lue=true ─────────────────────

  test('FC-04 : lireTout() met toutes les notifications en lue=true et nonLues=0', () async {
    when(mockDio.get<dynamic>('/notifications/count')).thenAnswer(
      (_) async => _ok({'nonLues': 2}, '/notifications/count'),
    );
    when(mockDio.get<dynamic>('/notifications')).thenAnswer(
      (_) async => _ok(
        [_notifJson(id: 'n1', lue: false), _notifJson(id: 'n2', lue: false)],
        '/notifications',
      ),
    );
    when(mockDio.put<dynamic>('/notifications/lire-toutes')).thenAnswer(
      (_) async => _ok({}, '/notifications/lire-toutes'),
    );

    final cubit = NotificationsCubit(mockApi);
    await cubit.charger();

    expect(cubit.state.nonLues, 2);

    await cubit.lireTout();

    expect(cubit.state.nonLues, 0);
    expect(cubit.state.notifications.every((n) => n.lue), isTrue);
  });

  // ── FC-05 : lireTout() après charger() avec 3 non-lues ───────────────────

  test('FC-05 : lireTout() fait passer nonLues de 3 à 0', () async {
    when(mockDio.get<dynamic>('/notifications/count')).thenAnswer(
      (_) async => _ok({'nonLues': 3}, '/notifications/count'),
    );
    when(mockDio.get<dynamic>('/notifications')).thenAnswer(
      (_) async => _ok(
        [
          _notifJson(id: 'n1', lue: false),
          _notifJson(id: 'n2', lue: false),
          _notifJson(id: 'n3', lue: false),
        ],
        '/notifications',
      ),
    );
    when(mockDio.put<dynamic>('/notifications/lire-toutes')).thenAnswer(
      (_) async => _ok({}, '/notifications/lire-toutes'),
    );

    final cubit = NotificationsCubit(mockApi);
    await cubit.charger();
    final avant = cubit.state.nonLues;

    await cubit.lireTout();

    expect(avant, 3);
    expect(cubit.state.nonLues, 0);
  });

  // ── FC-06 (bonus) : état initial ─────────────────────────────────────────

  test('FC-06 : état initial est vide avec loading=false', () {
    final cubit = NotificationsCubit(mockApi);
    expect(cubit.state.notifications, isEmpty);
    expect(cubit.state.nonLues, 0);
    expect(cubit.state.loading, isFalse);
  });

  // ── FC-07 (bonus) : charger() met loading=true pendant le chargement ──────
  // emit(loading:true) est synchrone (avant le 1er await), donc vérifiable
  // directement sur cubit.state sans passer par le stream.

  test('FC-07 : charger() passe loading à true puis false', () async {
    when(mockDio.get<dynamic>('/notifications/count')).thenAnswer(
      (_) async => _ok({'nonLues': 0}, '/notifications/count'),
    );
    when(mockDio.get<dynamic>('/notifications')).thenAnswer(
      (_) async => _ok(<dynamic>[], '/notifications'),
    );

    final cubit = NotificationsCubit(mockApi);

    expect(cubit.state.loading, isFalse); // état initial

    final future = cubit.charger(); // déclenche sans attendre
    expect(cubit.state.loading, isTrue); // emit(loading:true) synchrone

    await future;
    expect(cubit.state.loading, isFalse); // emit(loading:false) après les await
  });
}
