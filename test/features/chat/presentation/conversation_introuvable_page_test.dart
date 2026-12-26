import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/constants/app_constants.dart';
import 'package:kartier_mobile/features/chat/presentation/views/conversation_introuvable_page.dart';
import 'package:kartier_mobile/main.dart';

// Page affichée à la place d'une conversation quand l'adresse ne désigne aucune conversation
// possible (#21). Le câblage « /chat/<littéral> » → cette page est prouvé sur le vrai routeur
// (test/router/app_router_test.dart) ; ici, la page elle-même.

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  /// [ouvertureDirecte] : la page est la première de la pile (lien profond), sans retour possible.
  Future<void> monter(WidgetTester tester, {bool ouvertureDirecte = false, ThemeData Function()? theme}) async {
    final routeur = GoRouter(
      initialLocation: ouvertureDirecte ? '/chat/new' : '/ailleurs',
      routes: [
        GoRoute(path: AppConstants.homeRoute, builder: (_, __) => const Scaffold(body: Text('Écran accueil'))),
        GoRoute(
          path: '/ailleurs',
          builder: (context, _) => Scaffold(
            body: TextButton(onPressed: () => context.push('/chat/new'), child: const Text('Ouvrir')),
          ),
        ),
        GoRoute(path: '/chat/:conversationId', builder: (_, __) => const ConversationIntrouvablePage()),
      ],
    );
    addTearDown(routeur.dispose);
    await tester.pumpWidget(MaterialApp.router(theme: (theme ?? buildTheme)(), routerConfig: routeur));
    await tester.pumpAndSettle();
    if (!ouvertureDirecte) {
      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('dit que la conversation est introuvable, sous un titre « Conversation »', (tester) async {
    await monter(tester);

    expect(find.text('Cette conversation est introuvable.'), findsOneWidget);
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Conversation')), findsOneWidget);
  });

  testWidgets('ouverte par un lien (sans retour possible) : « Retour à l’accueil » ramène à l’accueil',
      (tester) async {
    await monter(tester, ouvertureDirecte: true);
    expect(find.byType(BackButton), findsNothing);

    await tester.tap(find.text('Retour à l’accueil'));
    await tester.pumpAndSettle();

    expect(find.text('Écran accueil'), findsOneWidget);
    // L'accueil REMPLACE la page (pas d'empilement) : elle ne reste pas cachée dessous.
    expect(find.byType(ConversationIntrouvablePage, skipOffstage: false), findsNothing);
  });

  testWidgets('ouverte depuis un écran : le retour y ramène', (tester) async {
    await monter(tester);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Ouvrir'), findsOneWidget);
  });

  for (final (nom, fabriqueTheme) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
    testWidgets('thème $nom : cibles tactiles ≥ 48 dp, libellées', (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester, ouvertureDirecte: true, theme: fabriqueTheme);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      poignee.dispose();
    });
  }

  testWidgets('thème sombre : contraste du texte (WCAG AA)', (tester) async {
    final poignee = tester.ensureSemantics();
    await monter(tester, ouvertureDirecte: true, theme: buildDarkTheme);

    await expectLater(tester, meetsGuideline(textContrastGuideline));
    poignee.dispose();
  });
}
