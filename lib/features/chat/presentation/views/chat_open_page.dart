import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../domain/repositories/chat_repository.dart';
import '../../../../injection/injection.dart';

/// Page intermédiaire : crée ou récupère la conversation avec un prestataire,
/// puis redirige automatiquement vers ChatPage.
class ChatOpenPage extends StatefulWidget {
  final String prestataireId;

  const ChatOpenPage({super.key, required this.prestataireId});

  @override
  State<ChatOpenPage> createState() => _ChatOpenPageState();
}

class _ChatOpenPageState extends State<ChatOpenPage> {
  @override
  void initState() {
    super.initState();
    _openAndRedirect();
  }

  Future<void> _openAndRedirect() async {
    try {
      final conversation = await getIt<ChatRepository>().openConversation(
        prestataireId: widget.prestataireId,
      );
      if (mounted) {
        context.replace(
          '/chat/${conversation.id}?nom=${Uri.encodeComponent(conversation.prestataireNom)}',
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Impossible d\'ouvrir la conversation'),
            backgroundColor: Colors.red,
          ),
        );
        context.pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
