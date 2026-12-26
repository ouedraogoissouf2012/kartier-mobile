import 'package:flutter/material.dart';

/// Boîte vide. Défile même sans contenu, pour que « tirer pour actualiser » marche aussi ici.
class EtatVideNotifications extends StatelessWidget {
  const EtatVideNotifications({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;

    return LayoutBuilder(
      builder: (context, contraintes) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: (contraintes.maxHeight - 64).clamp(0, double.infinity)),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Icon(Icons.notifications_none_rounded, size: 56, color: couleurs.onSurface),
                ),
                const SizedBox(height: 16),
                Text('Aucune notification', textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(
                  'Vous serez prévenu ici de l’avancement de vos demandes, de vos devis et de vos paiements.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: couleurs.onSurface),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
