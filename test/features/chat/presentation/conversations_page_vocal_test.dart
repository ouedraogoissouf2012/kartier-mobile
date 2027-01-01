import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/features/chat/domain/entities/conversation.dart';
import 'package:kartier_mobile/features/chat/presentation/views/conversations_page.dart';
import 'package:kartier_mobile/main.dart';

import '../fakes/fake_chat_repository.dart';
import '../fakes/fakes_vocal.dart';

Conversation _conversation(String id, {required bool vocal}) => Conversation(
      id: id,
      clientId: 'u-client-1',
      clientNom: 'Yao Kouassi',
      prestataireId: 'u-presta-1',
      prestataireNom: 'Awa Koné',
      dernierMessage: vocal
          ? messageVocalDeTest('m-$id', duree: const Duration(milliseconds: 754))
          : messageDeTest('m-$id', contenu: 'À demain'),
      createdAt: DateTime(2026, 12, 24),
    );

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> ouvrir(WidgetTester tester, List<Conversation> conversations) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: ConversationsPage(conversations: conversations, currentUserId: 'u-client-1', onTap: (_) {}),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('dernier message vocal : micro et durée (au moins 0:01), pas le texte de repli brut', (tester) async {
    await ouvrir(tester, [_conversation('c1', vocal: true)]);

    expect(find.text('Message vocal (0:01)'), findsOneWidget);
    expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);
  });

  testWidgets('dernier message texte : inchangé, sans micro', (tester) async {
    await ouvrir(tester, [_conversation('c1', vocal: false)]);

    expect(find.text('À demain'), findsOneWidget);
    expect(find.byIcon(Icons.mic_none_rounded), findsNothing);
  });
}
