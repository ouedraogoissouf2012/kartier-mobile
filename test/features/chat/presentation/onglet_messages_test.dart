import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/hors_ligne/lecture.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/conversations_cubit.dart';
import 'package:kartier_mobile/features/chat/presentation/views/onglet_messages.dart';
import 'package:kartier_mobile/main.dart';

import '../fakes/fake_chat_repository.dart';

// Onglet « Messages » de l'accueil hors ligne (#15). Tests bornés (un testWidgets bloqué n'est pas
// borné par `flutter test --timeout`).
const _delai = Timeout(Duration(seconds: 60));

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late FakeChatRepository depot;

  setUp(() => depot = FakeChatRepository()..conversations = [conversationDeTest('conv-1')]);

  Future<void> ouvrir(WidgetTester tester) async {
    final cubit = ConversationsCubit(depot);
    addTearDown(cubit.close);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: BlocProvider.value(value: cubit..load(), child: const OngletMessages(currentUserId: 'u-client-1')),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('liste de la copie locale : sous l’indicateur « Hors ligne · données du … »', (tester) async {
    depot.provenanceConversations =
        DuCache(enregistreLe: DateTime(2026, 12, 25, 18, 30), cause: CauseIndisponibilite.horsLigne);

    await ouvrir(tester);

    expect(find.text('Hors ligne · données du 25/12/2026 à 18:30'), findsOneWidget);
    expect(find.text('Awa Koné'), findsOneWidget);
  }, timeout: _delai);

  testWidgets('« Actualiser » relit la liste ; du serveur, l’indicateur disparaît', (tester) async {
    depot.provenanceConversations =
        DuCache(enregistreLe: DateTime(2026, 12, 25, 18, 30), cause: CauseIndisponibilite.horsLigne);
    await ouvrir(tester);
    depot.provenanceConversations = const DuServeur();

    await tester.tap(find.text('Actualiser'));
    await tester.pumpAndSettle();

    expect(depot.nbLecturesConversations, 2);
    expect(find.textContaining('Hors ligne'), findsNothing);
    expect(find.text('Awa Koné'), findsOneWidget);
  }, timeout: _delai);

  testWidgets('liste du serveur : aucun indicateur', (tester) async {
    await ouvrir(tester);

    expect(find.textContaining('Hors ligne'), findsNothing);
  }, timeout: _delai);

  testWidgets('hors ligne sans copie : le dit, et propose de réessayer', (tester) async {
    depot.erreurConversations = const NetworkFailure();

    await ouvrir(tester);

    expect(find.text(ConversationsCubit.messageHorsLigne), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);
  }, timeout: _delai);
}
