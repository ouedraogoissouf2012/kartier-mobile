import 'package:flutter/material.dart';

import '../regroupement_notifications.dart';
import '../viewmodels/notifications_cubit.dart';
import 'barre_non_lues.dart';
import 'tuile_notification.dart';

/// Boîte non vide : compteur et « Tout marquer comme lu » en tête, puis les notifications par
/// rubrique (« Aujourd’hui », « Hier », « Cette semaine », un mois).
///
/// Défile même courte, pour que « tirer pour actualiser » marche toujours.
class ListeNotifications extends StatelessWidget {
  const ListeNotifications({
    super.key,
    required this.etat,
    required this.maintenant,
    required this.onToutMarquerLu,
  });

  final NotificationsChargees etat;

  /// Date de l'appareil, qui fixe les rubriques.
  final DateTime maintenant;

  final VoidCallback onToutMarquerLu;

  @override
  Widget build(BuildContext context) {
    final groupes = regrouperParJour(etat.notifications, maintenant: maintenant);

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (etat.nonLues > 0)
          SliverToBoxAdapter(
            child: BarreNonLues(
              nonLues: etat.nonLues,
              marquageEnCours: etat.operation == OperationNotifications.marquage,
              onToutMarquerLu: etat.occupee ? null : onToutMarquerLu,
            ),
          ),
        for (final groupe in groupes) ...[
          SliverToBoxAdapter(child: _TitreRubrique(groupe.libelle)),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.separated(
              itemCount: groupe.elements.length,
              itemBuilder: (_, i) => TuileNotification(
                key: ValueKey(groupe.elements[i].notification.id),
                element: groupe.elements[i],
              ),
              separatorBuilder: (_, __) => const SizedBox(height: 8),
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

class _TitreRubrique extends StatelessWidget {
  const _TitreRubrique(this.libelle);

  final String libelle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Semantics(
        container: true,
        header: true,
        child: Text(
          libelle,
          style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.onSurface, letterSpacing: 0.3),
        ),
      ),
    );
  }
}
