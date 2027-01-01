import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/hors_ligne/lecture.dart';
import 'package:kartier_mobile/features/chat/domain/entities/envoi_message.dart';
import 'package:kartier_mobile/features/chat/presentation/libelles_vocal.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/chat_cubit.dart';

import '../fakes/envois_exemples.dart';
import '../fakes/fake_chat_repository.dart';
import 'montage_chat_page.dart';

// Écran d'une conversation hors ligne (#15). Chaque test est borné : `flutter test --timeout` ne
// borne pas un testWidgets bloqué (délai par défaut du binding : 10 min).
const _delai = Timeout(Duration(seconds: 60));

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late FakeChatRepository depot;

  setUp(() => depot = FakeChatRepository()..historique = [messageDeTest('m1', contenu: 'Bonjour')]);

  /// L'écran sous ses trois cubits : la conversation (sur [depot]) et, depuis les messages vocaux (#13),
  /// l'enregistrement et l'écoute, ici au repos.
  Widget ecran(ChatCubit cubit, {TransitionBuilder? builder}) {
    final vocal = cubitsVocauxAuRepos();
    return ecranDeConversation(
      chat: cubit,
      enregistrement: vocal.enregistrement,
      lecture: vocal.lecture,
      builder: builder,
    );
  }

  Future<ChatCubit> ouvrir(WidgetTester tester) async {
    final cubit = ChatCubit(repository: depot, conversationId: 'conv-1', currentUserId: 'u-client-1');
    addTearDown(cubit.close);
    await tester.pumpWidget(ecran(cubit));
    await tester.pumpAndSettle();
    return cubit;
  }

  group('messages en attente', () {
    testWidgets('déposé : affiché à droite avec « Envoi… » à la place de l’heure', (tester) async {
      depot.publierFile([envoiDeTest('a', contenu: 'Je passe demain')]);

      await ouvrir(tester);

      expect(find.text('Je passe demain'), findsOneWidget);
      expect(find.text('Envoi…'), findsOneWidget);
    }, timeout: _delai);

    testWidgets('réseau indisponible : « En attente du réseau »', (tester) async {
      depot.publierFile([envoiDeTest('a')], reseauIndisponible: true);

      await ouvrir(tester);

      expect(find.text('En attente du réseau'), findsOneWidget);
    }, timeout: _delai);

    testWidgets('écrire puis envoyer : le texte part dans la file, le champ est vidé', (tester) async {
      await ouvrir(tester);

      await tester.enterText(find.byType(TextField), 'À demain');
      // La zone de saisie (#13) montre le bouton d'envoi, à la place du micro, dès qu'un texte est saisi.
      await tester.pump();
      await tester.tap(find.byTooltip(LibellesVocal.envoyerTexte));
      await tester.pumpAndSettle();

      expect(depot.envois, [(conversationId: 'conv-1', contenu: 'À demain')]);
      expect(find.widgetWithText(TextField, 'À demain'), findsNothing);
    }, timeout: _delai);

    testWidgets('non confirmé : toucher ouvre le choix ; « Renvoyer quand même » renvoie', (tester) async {
      depot.publierFile([envoiDeTest('a', etat: EtatEnvoi.nonConfirme, contenu: 'Je passe demain')]);
      await ouvrir(tester);

      await tester.tap(find.text('Envoi non confirmé'));
      await tester.pumpAndSettle();

      expect(find.textContaining('peut-être déjà arrivé'), findsOneWidget);
      await tester.tap(find.text('Renvoyer quand même'));
      await tester.pumpAndSettle();

      expect(depot.renvois, ['a']);
      expect(find.text('Renvoyer quand même'), findsNothing, reason: 'la feuille se ferme');
    }, timeout: _delai);

    testWidgets('non confirmé : « Supprimer » l’abandonne', (tester) async {
      depot.publierFile([envoiDeTest('a', etat: EtatEnvoi.nonConfirme)]);
      await ouvrir(tester);

      await tester.tap(find.text('Envoi non confirmé'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();

      expect(depot.abandons, ['a']);
    }, timeout: _delai);

    testWidgets('refusé : le motif du serveur, et seulement « Supprimer »', (tester) async {
      depot.publierFile([envoiDeTest('a', etat: EtatEnvoi.refuse, motifRefus: 'Accès refusé à cette conversation')]);
      await ouvrir(tester);

      await tester.tap(find.text('Non envoyé'));
      await tester.pumpAndSettle();

      expect(find.text('Accès refusé à cette conversation'), findsOneWidget);
      expect(find.text('Renvoyer quand même'), findsNothing);
      expect(find.text('Supprimer'), findsOneWidget);
    }, timeout: _delai);

    testWidgets('feuille de décision lisible en très grand texte (défile, ne déborde pas)', (tester) async {
      tester.view.physicalSize = const Size(360 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      depot.publierFile([envoiDeTest('a', etat: EtatEnvoi.nonConfirme)]);
      final cubit = ChatCubit(repository: depot, conversationId: 'conv-1', currentUserId: 'u-client-1');
      addTearDown(cubit.close);
      await tester.pumpWidget(ecran(
        cubit,
        builder: (context, enfant) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
          child: enfant!,
        ),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Envoi non confirmé'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Supprimer'), 100, scrollable: find.byType(Scrollable).last);
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(depot.abandons, ['a']);
    }, timeout: _delai);

    testWidgets('« Envoi… » ne propose aucune action (sort encore inconnu ou en route)', (tester) async {
      depot.publierFile([envoiDeTest('a', etat: EtatEnvoi.enCours, contenu: 'Pas encore arrivé')]);
      await ouvrir(tester);

      await tester.tap(find.text('Envoi…'));
      await tester.pumpAndSettle();

      expect(find.text('Supprimer'), findsNothing);
    }, timeout: _delai);

    testWidgets('statut actionnable : un bouton pour le lecteur d’écran, cible de 48 dp', (tester) async {
      final semantique = tester.ensureSemantics();
      depot.publierFile([envoiDeTest('a', etat: EtatEnvoi.nonConfirme)]);
      await ouvrir(tester);

      expect(
        tester.getSemantics(find.text('Envoi non confirmé')),
        containsSemantics(label: 'Envoi non confirmé', isButton: true, hint: 'Toucher pour choisir'),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      semantique.dispose();
    }, timeout: _delai);
  });

  group('indicateur hors ligne', () {
    testWidgets('messages de la copie locale : « Hors ligne · date », et « Actualiser » relit', (tester) async {
      depot.provenanceHistorique =
          DuCache(enregistreLe: DateTime(2026, 12, 25, 18, 30), cause: CauseIndisponibilite.horsLigne);
      await ouvrir(tester);

      expect(find.text('Hors ligne · 25/12 à 18:30'), findsOneWidget);
      expect(find.text('Bonjour'), findsOneWidget, reason: 'les messages enregistrés restent lisibles');

      depot.provenanceHistorique = const DuServeur();
      await tester.tap(find.byTooltip('Actualiser'));
      await tester.pumpAndSettle();

      expect(depot.lecturesHistorique, ['conv-1', 'conv-1']);
      expect(find.text('Hors ligne · 25/12 à 18:30'), findsNothing);
      expect(find.byTooltip('Actualiser'), findsNothing);
    }, timeout: _delai);

    testWidgets('annoncé en entier au lecteur d’écran (date avec l’année)', (tester) async {
      final semantique = tester.ensureSemantics();
      depot.provenanceHistorique =
          DuCache(enregistreLe: DateTime(2026, 12, 25, 18, 30), cause: CauseIndisponibilite.horsLigne);
      await ouvrir(tester);

      // Le titre de la barre fusionne ses textes : le libellé complet y figure, date avec l'année.
      expect(find.bySemanticsLabel(RegExp('Hors ligne · données du 25/12/2026 à 18:30')), findsOneWidget);
      semantique.dispose();
    }, timeout: _delai);

    testWidgets('messages du serveur : ni indicateur, ni « En ligne » inventé, ni bouton', (tester) async {
      await ouvrir(tester);

      expect(find.textContaining('Hors ligne'), findsNothing);
      expect(find.text('En ligne'), findsNothing);
      expect(find.byTooltip('Actualiser'), findsNothing);
    }, timeout: _delai);
  });
}
