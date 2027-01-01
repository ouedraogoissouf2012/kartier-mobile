import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/hors_ligne/lecture.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/conversations_cubit.dart';

import '../../../helpers/erreurs_reseau.dart';
import '../../../helpers/etats_emis.dart';
import '../fakes/fake_chat_repository.dart';

void main() {
  late FakeChatRepository depot;
  late ConversationsCubit cubit;

  setUp(() {
    depot = FakeChatRepository();
    cubit = ConversationsCubit(depot);
  });

  tearDown(() => cubit.close());

  test('état initial : ConversationsInitial', () {
    expect(cubit.state, ConversationsInitial());
  });

  test('load : ConversationsLoading puis la liste du repository', () async {
    depot.conversations = [conversationDeTest('conv-1'), conversationDeTest('conv-2')];

    final etats = await etatsEmisPendant(cubit, cubit.load);

    expect(etats, [ConversationsLoading(), ConversationsLoaded(depot.conversations)]);
  });

  test('load sans conversation : liste vide, pas une erreur', () async {
    final etats = await etatsEmisPendant(cubit, cubit.load);

    expect(etats, [ConversationsLoading(), ConversationsLoaded(const [])]);
  });

  test('load en échec : message d’erreur affichable', () async {
    depot.erreurConversations = erreurHttp(500);

    final etats = await etatsEmisPendant(cubit, cubit.load);

    expect(etats, [
      ConversationsLoading(),
      ConversationsError('Impossible de charger les conversations'),
    ]);
  });

  test('hors ligne sans copie : message qui l’explique (#15)', () async {
    depot.erreurConversations = const NetworkFailure();

    final etats = await etatsEmisPendant(cubit, cubit.load);

    expect(etats, [ConversationsLoading(), ConversationsError(ConversationsCubit.messageHorsLigne)]);
  });

  test('liste venue de la copie locale : sa provenance est dans l’état (#15)', () async {
    final copie = DuCache(enregistreLe: DateTime.utc(2026, 12, 25, 18), cause: CauseIndisponibilite.horsLigne);
    depot
      ..conversations = [conversationDeTest('conv-1')]
      ..provenanceConversations = copie;

    final etats = await etatsEmisPendant(cubit, cubit.load);

    expect(etats, [ConversationsLoading(), ConversationsLoaded(depot.conversations, provenance: copie)]);
    expect(etats.last, isNot(ConversationsLoaded(depot.conversations)));
  });

  test('page fermée pendant la lecture : rien n’est émis, sans erreur', () async {
    final lecture = cubit.load();
    await cubit.close();
    await lecture;
  });

  test('un nouvel appel après une erreur recharge la liste', () async {
    depot.erreurConversations = erreurHorsLigne();
    await cubit.load();
    depot
      ..erreurConversations = null
      ..conversations = [conversationDeTest('conv-1')];

    final etats = await etatsEmisPendant(cubit, cubit.load);

    expect(etats, [ConversationsLoading(), ConversationsLoaded(depot.conversations)]);
  });
}
