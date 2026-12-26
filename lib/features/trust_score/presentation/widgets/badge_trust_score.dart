import 'package:flutter/material.dart';

import '../../../../core/theme/couleurs_statut.dart';
import '../../domain/entities/apercu_trust_score.dart';
import '../../domain/entities/niveau_confiance.dart';
import '../libelles_trust_score.dart';

/// Badge coloré du Trust Score (#10) : le niveau de confiance lu dans le score, et le score
/// lui-même (« Confiance élevée · 85/100 »).
///
/// La couleur n'est jamais seule à porter l'information : chaque niveau a aussi son libellé et
/// son icône (une, deux ou trois barres). Couleurs : jetons de statut du thème
/// ([CouleursStatut]), lisibles dans les deux thèmes — danger pour un score faible, attention
/// pour un score moyen, succès pour un score élevé. Sans score (nouveau prestataire), le badge
/// le dit, dans les couleurs neutres de la surface : ni 0, ni niveau, ni couleur de jugement.
///
/// Purement visuel : il n'a pas d'action propre (un toucher revient à son parent).
class BadgeTrustScore extends StatelessWidget {
  const BadgeTrustScore({super.key, required this.apercu});

  final ApercuTrustScore apercu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (fond, contenu) = _couleurs(theme);

    return DecoratedBox(
      decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(40)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: Icon(_icone, size: 16, color: contenu)),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                LibellesTrustScore.badge(apercu),
                semanticsLabel: LibellesTrustScore.badgeSemantique(apercu),
                style: theme.textTheme.labelMedium?.copyWith(color: contenu, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData get _icone => switch (apercu.niveau) {
        NiveauConfiance.faible => Icons.signal_cellular_alt_1_bar_rounded,
        NiveauConfiance.moyen => Icons.signal_cellular_alt_2_bar_rounded,
        NiveauConfiance.eleve => Icons.signal_cellular_alt_rounded,
        null => Icons.hourglass_empty_rounded,
      };

  /// Fond et contenu (texte, icône) du badge.
  (Color, Color) _couleurs(ThemeData theme) {
    final statut = CouleursStatut.de(theme);
    return switch (apercu.niveau) {
      NiveauConfiance.faible => (statut.fondDanger, statut.contenuDanger),
      NiveauConfiance.moyen => (statut.fondAttention, statut.contenuAttention),
      NiveauConfiance.eleve => (statut.fondSucces, statut.contenuSucces),
      null => (theme.colorScheme.surfaceContainerHighest, theme.colorScheme.onSurface),
    };
  }
}
