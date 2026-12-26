import 'package:flutter/material.dart';

import '../../../../core/theme/couleurs_statut.dart';
import '../../domain/entities/saisie_revue.dart';
import '../libelles_revue.dart';

/// Saisie d'une note de 1 à 5 étoiles, utilisable sans la vue et sans le geste :
/// - pour un lecteur d'écran, chaque étoile est un bouton radio du groupe « Votre note »
///   (« 4 étoiles sur 5 : Bien », coché ou non), activable au clavier ;
/// - chaque étoile offre une cible de 48 dp au moins ;
/// - la note choisie est aussi écrite (« 4/5 · Bien ») : rien ne repose sur la seule couleur, et une
///   étoile retenue est pleine, les autres évidées.
class SelecteurNote extends StatelessWidget {
  const SelecteurNote({super.key, required this.valeur, required this.onChanged, this.erreur});

  final int? valeur;

  /// `null` : sélecteur inactif (envoi en cours).
  final ValueChanged<int>? onChanged;

  /// Erreur de saisie à afficher sous les étoiles.
  final String? erreur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final valeur = this.valeur;
    final erreur = this.erreur;
    final onChanged = this.onChanged;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Votre note', style: theme.textTheme.titleSmall?.copyWith(color: couleurs.onSurface)),
        const SizedBox(height: 4),
        Wrap(
          children: [
            for (var note = SaisieRevue.noteMin; note <= SaisieRevue.noteMax; note++)
              MergeSemantics(
                child: Semantics(
                  inMutuallyExclusiveGroup: true,
                  checked: valeur == note,
                  label: LibellesRevue.etoile(note),
                  child: IconButton(
                    key: ValueKey('etoile-$note'),
                    onPressed: onChanged == null ? null : () => onChanged(note),
                    iconSize: 36,
                    // Pleine : `onPrimaryContainer`, au moins 3:1 sur la feuille dans les deux thèmes
                    // (`primary` clair n'atteint pas 3:1) ; évidée : `onSurfaceVariant`.
                    icon: Icon(
                      valeur != null && note <= valeur ? Icons.star_rounded : Icons.star_border_rounded,
                      color: valeur != null && note <= valeur ? couleurs.onPrimaryContainer : couleurs.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
        Text(
          valeur == null
              ? 'Aucune note choisie'
              : '${LibellesRevue.noteSur5(valeur)} · ${LibellesRevue.qualificatif(valeur)}',
          style: theme.textTheme.bodyMedium?.copyWith(color: couleurs.onSurface),
        ),
        if (erreur != null) ...[
          const SizedBox(height: 4),
          Semantics(
            liveRegion: true,
            child: Text(
              erreur,
              style: theme.textTheme.bodySmall?.copyWith(color: CouleursStatut.de(theme).contenuDanger),
            ),
          ),
        ],
      ],
    );
  }
}
