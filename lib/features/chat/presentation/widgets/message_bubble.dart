import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/entities/message.dart';
import '../../domain/entities/message_en_attente.dart';
import '../viewmodels/lecture_vocale_cubit.dart';
import 'lecteur_vocal.dart';
import 'statut_envoi.dart';

class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMine;

  const MessageBubble({super.key, required this.message, required this.isMine});

  /// Largeur du lecteur d'un message vocal dans sa bulle.
  static const largeurLecteur = 232.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final time = DateFormat('HH:mm').format(message.createdAt);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment:
            isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Avatar interlocuteur
          if (!isMine) ...[
            CircleAvatar(
              radius: 14,
              backgroundColor: theme.colorScheme.secondaryContainer,
              child: Text(
                message.auteurNom.isNotEmpty
                    ? message.auteurNom[0].toUpperCase()
                    : '?',
                style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.onSecondaryContainer),
              ),
            ),
            const SizedBox(width: 6),
          ],
          // Bulle
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isMine
                    ? theme.colorScheme.primary
                    : theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isMine ? 18 : 4),
                  bottomRight: Radius.circular(isMine ? 4 : 18),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (!isMine)
                    Text(
                      message.auteurNom,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  if (message.estVocal)
                    // Message vocal (#13) : un lecteur à la place du texte de repli du serveur.
                    SizedBox(
                      width: largeurLecteur,
                      child: LecteurVocal(
                        source: SourceMessage.depuis(message),
                        couleur: isMine ? theme.colorScheme.onPrimary : theme.colorScheme.onSurfaceVariant,
                      ),
                    )
                  else
                    Text(
                      message.contenu,
                      style: TextStyle(
                        color: isMine
                            ? theme.colorScheme.onPrimary
                            : theme.colorScheme.onSurfaceVariant,
                        fontSize: 15,
                      ),
                    ),
                  const SizedBox(height: 4),
                  // Message pas encore confirmé par le serveur (#15) : son état d'envoi à la place de
                  // l'heure.
                  if (message case final MessageEnAttente enAttente)
                    StatutEnvoi(message: enAttente, couleur: theme.colorScheme.onPrimary)
                  else
                    Text(
                      time,
                      style: TextStyle(
                        fontSize: 10,
                        color: isMine
                            ? theme.colorScheme.onPrimary.withValues(alpha: 0.7)
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (isMine) const SizedBox(width: 6),
        ],
      ),
    );
  }
}
