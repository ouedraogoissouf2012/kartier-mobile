import 'package:flutter/material.dart';

import '../../../../core/error/cause_echec_chargement.dart';
import '../libelles_revue.dart';

/// Échec du chargement de la revue : ce qui s'est passé, dit simplement, et « Réessayer » quand une
/// nouvelle tentative a un sens. Même présentation que l'échec des notifications (#8).
class EtatEchecRevue extends StatelessWidget {
  const EtatEchecRevue({super.key, required this.cause, required this.onReessayer});

  final CauseEchecChargement cause;
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final (titre, message) = LibellesRevue.echecChargement(cause);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
          ExcludeSemantics(
            child: Icon(
              cause == CauseEchecChargement.horsLigne ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
              size: 48,
              color: couleurs.onSurface,
            ),
          ),
          const SizedBox(height: 12),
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
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onReessayer,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Réessayer'),
            ),
          ],
        ],
      ),
    );
  }
}
