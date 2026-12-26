import 'package:flutter/material.dart';

import '../../../../core/error/cause_echec_chargement.dart';

/// Échec du premier chargement : ce qui s'est passé, dit simplement (jamais le texte technique),
/// et « Réessayer » quand une nouvelle tentative a un sens. Même présentation que l'échec du
/// profil (#7).
class EtatEchecNotifications extends StatelessWidget {
  const EtatEchecNotifications({super.key, required this.cause, required this.onReessayer});

  final CauseEchecChargement cause;
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final (icone, titre, message) = switch (cause) {
      CauseEchecChargement.horsLigne => (
          Icons.wifi_off_rounded,
          'Pas de connexion internet',
          'Vérifiez votre connexion, puis réessayez.',
        ),
      CauseEchecChargement.introuvable => (
          Icons.error_outline_rounded,
          'Notifications indisponibles',
          'Ce service ne répond pas pour le moment.',
        ),
      CauseEchecChargement.inconnue => (
          Icons.error_outline_rounded,
          'Notifications indisponibles',
          'Vos notifications n’ont pas pu être chargées. Réessayez dans un instant.',
        ),
    };

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: Icon(icone, size: 56, color: couleurs.onSurface)),
            const SizedBox(height: 16),
            Semantics(
              container: true,
              liveRegion: true,
              child: Column(
                children: [
                  Text(titre, textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(color: couleurs.onSurface),
                  ),
                ],
              ),
            ),
            if (cause.peutReessayer) ...[
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: onReessayer,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Réessayer'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
