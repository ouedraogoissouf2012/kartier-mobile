import 'package:flutter/material.dart';

import 'libelles_pertinence.dart';

/// En tête des résultats d'une recherche classée par pertinence (#17) : dit dans quel ordre ils
/// viennent, puisque la distance, affichée sur chaque carte, n'est pas le seul critère.
class LegendeClassement extends StatelessWidget {
  const LegendeClassement({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final encre = theme.colorScheme.onSurface;

    return Row(
      children: [
        ExcludeSemantics(child: Icon(Icons.sort_rounded, size: 18, color: encre)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            LibellesPertinence.legendeClassement,
            style: theme.textTheme.bodySmall?.copyWith(color: encre, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
