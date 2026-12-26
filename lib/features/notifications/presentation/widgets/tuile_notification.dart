import 'package:flutter/material.dart';

import '../regroupement_notifications.dart';

/// Une notification de la liste : pastille, titre, message complet, horodatage.
///
/// Non lue, elle se distingue sans dépendre de la couleur seule : fond teinté, titre en gras,
/// point et icône active, et « Non lue » en tête de son annonce aux lecteurs d'écran.
///
/// Elle n'est pas interactive : le backend ne permet pas encore de marquer une seule
/// notification (kartier-backend #76) et ne dit pas vers quel écran elle mène. Une carte qui
/// réagirait au toucher sans rien faire tromperait l'utilisateur.
class TuileNotification extends StatelessWidget {
  const TuileNotification({super.key, required this.element});

  final NotificationDatee element;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final notification = element.notification;
    final nonLue = !notification.lue;

    // Une seule annonce par notification, dans l'ordre de lecture voulu.
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: [if (nonLue) 'Non lue', notification.titre, notification.message, element.horodatage].join('\n'),
      child: Card(
        // Lue : couleur des cartes du thème.
        color: nonLue ? couleurs.surfaceContainerHighest : null,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PastilleNotification(nonLue: nonLue),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            notification.titre,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: couleurs.onSurface,
                              fontWeight: nonLue ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ),
                        if (nonLue) ...[
                          const SizedBox(width: 8),
                          const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: IndicateurNonLue(),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(notification.message, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 8),
                    Text(element.horodatage, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pastille d'icône d'une notification. Une seule icône pour toutes : le backend n'expose pas
/// encore le type d'une notification (paiement, devis, litige…).
class PastilleNotification extends StatelessWidget {
  const PastilleNotification({super.key, required this.nonLue});

  final bool nonLue;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        // Non lue : fond `primaryContainer` sur la carte teintée ; lue : `surfaceContainerHighest`
        // sur la carte blanche. L'icône garde 3:1 sur son fond dans les deux thèmes.
        color: nonLue ? couleurs.primaryContainer : couleurs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: SizedBox.square(
        dimension: 40,
        child: Icon(
          nonLue ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
          size: 22,
          color: nonLue ? couleurs.onPrimaryContainer : couleurs.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Point « non lue », à côté du titre.
class IndicateurNonLue extends StatelessWidget {
  const IndicateurNonLue({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        // `onPrimaryContainer` plutôt que `primary` : ≥ 3:1 sur la carte teintée dans les deux
        // thèmes (`primary` clair n'atteint que 2,7:1).
        color: Theme.of(context).colorScheme.onPrimaryContainer,
        shape: BoxShape.circle,
      ),
      child: const SizedBox.square(dimension: 10),
    );
  }
}
