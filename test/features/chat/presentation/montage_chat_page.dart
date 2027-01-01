import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/chat_cubit.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/enregistrement_vocal_cubit.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/lecture_vocale_cubit.dart';
import 'package:kartier_mobile/features/chat/presentation/views/chat_page.dart';
import 'package:kartier_mobile/main.dart';

import '../../kyc/fakes/fakes_kyc.dart' show FakeReglagesApplication;
import '../fakes/fakes_vocal.dart';

/// L'écran de la conversation « conv-1 » de l'utilisateur « u-client-1 » avec Awa Koné, sous les trois
/// cubits qu'il lit, comme le monte la route `/chat/:id` (`app_router.dart`) : la conversation et sa file
/// d'envoi hors ligne (#15), l'enregistrement et l'écoute des messages vocaux (#13).
Widget ecranDeConversation({
  required ChatCubit chat,
  required EnregistrementVocalCubit enregistrement,
  required LectureVocaleCubit lecture,
  ThemeData? theme,
  TransitionBuilder? builder,
}) =>
    MaterialApp(
      theme: theme ?? buildTheme(),
      builder: builder,
      home: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: chat),
          BlocProvider.value(value: enregistrement),
          BlocProvider.value(value: lecture),
        ],
        child: const ChatPage(conversationId: 'conv-1', interlocuteurNom: 'Awa Koné', currentUserId: 'u-client-1'),
      ),
    );

/// Cubits vocaux de « conv-1 » sur des substituts au repos (micro, dépôt, minuteur, lecteur neufs), pour les
/// tests de l'écran qui n'enregistrent ni n'écoutent rien. Fermés à la fin du test.
///
/// À appeler dans le corps du test (zone du temps simulé de `testWidgets`), comme le [ChatCubit].
({EnregistrementVocalCubit enregistrement, LectureVocaleCubit lecture}) cubitsVocauxAuRepos() {
  final depot = FakeMessageVocalRepository();
  final enregistrement = EnregistrementVocalCubit(
    conversationId: 'conv-1',
    enregistreur: FakeEnregistreurVocal(),
    depot: depot,
    minuteur: FakeMinuteur(),
    reglages: FakeReglagesApplication(),
  );
  final lecture = LectureVocaleCubit(lecteur: FakeLecteurAudio(), depot: depot, fichiers: FakeFichiersVocaux());
  addTearDown(enregistrement.close);
  addTearDown(lecture.close);
  return (enregistrement: enregistrement, lecture: lecture);
}
