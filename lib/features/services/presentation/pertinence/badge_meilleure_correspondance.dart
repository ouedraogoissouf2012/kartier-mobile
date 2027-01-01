import 'package:flutter/material.dart';

import '../../../../core/theme/couleurs_mise_en_avant.dart';
import 'libelles_pertinence.dart';

/// Badge « Meilleure correspondance » (#17), porté par les trois premiers résultats d'une recherche
/// classée par pertinence (`ClassementRecherche.estMeilleureCorrespondance`).
///
/// Jetons « mise en avant » du thème ([CouleursMiseEnAvant]), lisibles dans les deux thèmes ; le
/// texte porte l'information, l'icône n'est que décorative. Purement visuel : un toucher revient
/// à son parent (la carte).
class BadgeMeilleureCorrespondance extends StatelessWidget {
  const BadgeMeilleureCorrespondance({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = CouleursMiseEnAvant.de(theme);

    return DecoratedBox(
      decoration: BoxDecoration(color: couleurs.fond, borderRadius: BorderRadius.circular(40)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: Icon(Icons.workspace_premium_rounded, size: 16, color: couleurs.contenu)),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                LibellesPertinence.meilleureCorrespondance,
                style: theme.textTheme.labelMedium?.copyWith(color: couleurs.contenu, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
