import 'package:flutter/material.dart';

import '../../../../core/theme/couleurs_statut.dart';
import '../libelles_revue.dart';

/// Annonce d'une note envoyée ou refusée, dans la feuille (un SnackBar resterait caché sous elle).
/// Zone « live » : les lecteurs d'écran la lisent dès qu'elle paraît. Le ton se lit à la fois par
/// l'icône, la couleur et le texte.
class BandeauRevue extends StatelessWidget {
  const BandeauRevue({super.key, required this.annonce});

  final AnnonceRevue annonce;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statut = CouleursStatut.de(theme);
    final (fond, contenu, icone) = switch (annonce.ton) {
      TonAnnonce.succes => (statut.fondSucces, statut.contenuSucces, Icons.check_circle_outline_rounded),
      TonAnnonce.attention => (statut.fondAttention, statut.contenuAttention, Icons.info_outline_rounded),
      TonAnnonce.danger => (statut.fondDanger, statut.contenuDanger, Icons.error_outline_rounded),
    };

    return Semantics(
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(child: Icon(icone, color: contenu)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(annonce.message, style: theme.textTheme.bodyMedium?.copyWith(color: contenu)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
