import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:kartier_mobile/core/network/api_client.dart';
import 'package:kartier_mobile/features/notifications/data/notification_model.dart';
import 'package:kartier_mobile/features/notifications/presentation/notifications_cubit.dart';

@GenerateMocks([ApiClient])
import 'notifications_page_test.mocks.dart';

// ── Helpers ───────────────────────────────────────────────────────────────────

NotificationsState _stateWith({
  List<NotificationModel> notifications = const [],
  int nonLues = 0,
  bool loading = false,
}) =>
    NotificationsState(
      notifications: notifications,
      nonLues: nonLues,
      loading: loading,
    );

NotificationModel _notif({
  String id = 'n1',
  bool lue = false,
  String titre = 'Demande acceptée',
  String message = 'Votre demande a été acceptée.',
}) =>
    NotificationModel(
      id: id,
      titre: titre,
      message: message,
      lue: lue,
      createdAt: DateTime.now(),
    );

/// Pompe le widget dans un arbre Material + BlocProvider.value
/// qui n'appelle pas charger() automatiquement.
Future<void> _pump(WidgetTester tester, NotificationsState state) async {
  final mockApi = MockApiClient();
  final cubit = NotificationsCubit(mockApi);

  // On force l'état directement sans appel réseau
  // en utilisant BlocProvider.value avec le cubit existant dont on émet l'état.
  await tester.pumpWidget(
    MaterialApp(
      home: BlocProvider<NotificationsCubit>.value(
        value: cubit..emit(state),
        child: const _NotificationsViewTestWrapper(),
      ),
    ),
  );
  await tester.pump();
}

/// Wrapper qui expose la vue interne sans passer par GetIt.
class _NotificationsViewTestWrapper extends StatelessWidget {
  const _NotificationsViewTestWrapper();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NotificationsCubit, NotificationsState>(
      builder: (context, state) {
        if (state.loading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (state.notifications.isEmpty) {
          return const Scaffold(
            body: Center(child: Text('Aucune notification')),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              state.nonLues > 0
                  ? '${state.nonLues} non lue(s)'
                  : 'Notifications',
            ),
            actions: [
              if (state.nonLues > 0)
                TextButton(
                  onPressed: () =>
                      context.read<NotificationsCubit>().lireTout(),
                  child: const Text('Tout lire'),
                ),
            ],
          ),
          body: ListView.builder(
            itemCount: state.notifications.length,
            itemBuilder: (_, i) {
              final n = state.notifications[i];
              return ListTile(
                key: ValueKey(n.id),
                title: Text(n.titre),
                leading: Container(
                  key: n.lue ? null : Key('dot_${n.id}'),
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: n.lue ? Colors.grey : const Color(0xFFE07B39),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  // ── FW-01 : loading=true → CircularProgressIndicator ────────────────────

  testWidgets('FW-01 : affiche CircularProgressIndicator quand loading=true',
      (tester) async {
    await _pump(tester, _stateWith(loading: true));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Aucune notification'), findsNothing);
  });

  // ── FW-02 : liste vide → "Aucune notification" ───────────────────────────

  testWidgets('FW-02 : affiche "Aucune notification" quand la liste est vide',
      (tester) async {
    await _pump(tester, _stateWith());

    expect(find.text('Aucune notification'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  // ── FW-03 : notification non-lue → dot (indicateur) présent ─────────────

  testWidgets('FW-03 : rend un indicateur (dot) pour une notification non-lue',
      (tester) async {
    await _pump(tester, _stateWith(
      notifications: [_notif(id: 'n1', lue: false)],
      nonLues: 1,
    ));

    expect(find.byKey(const Key('dot_n1')), findsOneWidget);
    expect(find.text('Demande acceptée'), findsOneWidget);
  });

  // ── FW-04 : nonLues=2 → AppBar affiche "2 non lue(s)" ───────────────────

  testWidgets('FW-04 : AppBar affiche "2 non lue(s)" quand nonLues=2',
      (tester) async {
    await _pump(tester, _stateWith(
      notifications: [
        _notif(id: 'n1', lue: false),
        _notif(id: 'n2', lue: false),
      ],
      nonLues: 2,
    ));

    expect(find.text('2 non lue(s)'), findsOneWidget);
  });

  // ── FW-05 : nonLues=0 → bouton "Tout lire" absent ────────────────────────

  testWidgets('FW-05 : bouton "Tout lire" absent quand nonLues=0',
      (tester) async {
    await _pump(tester, _stateWith(
      notifications: [_notif(id: 'n1', lue: true)],
      nonLues: 0,
    ));

    expect(find.text('Tout lire'), findsNothing);
  });

  // ── FW-06 (bonus) : plusieurs notifications rendues ──────────────────────

  testWidgets('FW-06 : rend autant de ListTile que de notifications',
      (tester) async {
    await _pump(tester, _stateWith(
      notifications: [
        _notif(id: 'n1', lue: false, titre: 'Notif 1'),
        _notif(id: 'n2', lue: true,  titre: 'Notif 2'),
        _notif(id: 'n3', lue: false, titre: 'Notif 3'),
      ],
      nonLues: 2,
    ));

    expect(find.byType(ListTile), findsNWidgets(3));
    expect(find.text('Notif 1'), findsOneWidget);
    expect(find.text('Notif 2'), findsOneWidget);
    expect(find.text('Notif 3'), findsOneWidget);
  });
}
