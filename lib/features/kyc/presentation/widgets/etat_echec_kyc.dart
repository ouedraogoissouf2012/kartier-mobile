import 'package:flutter/material.dart';

import '../libelles_kyc.dart';
import '../viewmodels/verification_identite_cubit.dart';

/// Échec du chargement du dossier : ce qui s'est passé, dit simplement, et « Réessayer » quand une
/// nouvelle tentative a un sens. Même présentation que l'échec de la revue (#11).
class EtatEchecKyc extends StatelessWidget {
  const EtatEchecKyc({super.key, required this.cause, required this.onReessayer});

  final CauseEchecDossier cause;
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final (titre, message) = LibellesKyc.echecDossier(cause);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ExcludeSemantics(
            child: Icon(
              cause == CauseEchecDossier.horsLigne ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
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
              label: const Text(LibellesKyc.reessayer),
            ),
          ],
        ],
      ),
    );
  }
}
