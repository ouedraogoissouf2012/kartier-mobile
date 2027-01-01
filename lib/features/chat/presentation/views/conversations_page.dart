import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/entities/conversation.dart';
import '../libelles_vocal.dart';

class ConversationsPage extends StatelessWidget {
  final List<Conversation> conversations;
  final String currentUserId;
  final void Function(Conversation) onTap;
  final bool loading;

  const ConversationsPage({
    super.key,
    required this.conversations,
    required this.currentUserId,
    required this.onTap,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());

    if (conversations.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.chat_bubble_outline, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            const Text('Aucune conversation'),
            const SizedBox(height: 8),
            const Text('Contactez un prestataire depuis la recherche',
                style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: conversations.length,
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
      itemBuilder: (_, i) {
        final conv = conversations[i];
        final interlocuteur = conv.interlocuteurNom(currentUserId);
        final dernierMsg = conv.dernierMessage;

        return ListTile(
          leading: CircleAvatar(
            radius: 24,
            child: Text(
              interlocuteur.isNotEmpty ? interlocuteur[0].toUpperCase() : '?',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          title: Text(interlocuteur,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: dernierMsg != null
              ? Row(
                  children: [
                    if (dernierMsg.audio case final audio?) ...[
                      // Message vocal (#13) : icône du micro et durée, plutôt que le texte de repli.
                      const ExcludeSemantics(child: Icon(Icons.mic_none_rounded, size: 16, color: Colors.grey)),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          LibellesVocal.apercuConversation(audio.duree),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.grey),
                        ),
                      ),
                    ] else
                      Flexible(
                        child: Text(
                          dernierMsg.contenu,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.grey),
                        ),
                      ),
                  ],
                )
              : const Text('Nouvelle conversation',
                  style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)),
          trailing: dernierMsg != null
              ? Text(
                  DateFormat('HH:mm').format(dernierMsg.createdAt),
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                )
              : null,
          onTap: () => onTap(conv),
        );
      },
    );
  }
}
