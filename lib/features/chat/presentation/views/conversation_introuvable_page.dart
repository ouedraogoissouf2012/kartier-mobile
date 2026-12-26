import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';

/// Affichée à la place d'une conversation quand l'adresse n'en désigne aucune possible : un segment
/// qui n'est pas un identifiant du serveur (l'ancienne « /chat/new », lien périmé ou mal formé, #21).
/// La page de la conversation n'est alors jamais construite : ni lecture, ni abonnement temps réel,
/// ni envoi vers une conversation qui n'existe pas.
class ConversationIntrouvablePage extends StatelessWidget {
  const ConversationIntrouvablePage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Conversation')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Cette conversation est introuvable.',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 16),
              // Ouverte par un lien, la page peut être la seule de la pile : sans ce bouton, aucun
              // retour ne serait possible.
              OutlinedButton(
                onPressed: () => context.go(AppConstants.homeRoute),
                child: const Text('Retour à l’accueil'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
