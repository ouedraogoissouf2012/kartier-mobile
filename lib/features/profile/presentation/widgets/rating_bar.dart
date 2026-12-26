import 'package:flutter/material.dart';

/// Cinq étoiles pleines, à moitié ou vides selon [note] (sur 5).
///
/// Purement décoratives : exclues des lecteurs d'écran, et toujours accompagnées de la note
/// écrite par l'appelant, si bien que leur contraste ne porte aucune information.
/// La saisie d'une note (revue en double aveugle) : `SelecteurNote`, dans `features/revue`.
class RatingBar extends StatelessWidget {
  final double note;
  final double taille;

  const RatingBar({super.key, required this.note, this.taille = 20});

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final pleine = couleurs.secondary;
    final vide = couleurs.onSurface.withValues(alpha: 0.25);

    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(5, (i) {
          final remplie = i < note.floor();
          final moitie = !remplie && i < note;
          return Icon(
            moitie ? Icons.star_half_rounded : Icons.star_rounded,
            color: remplie || moitie ? pleine : vide,
            size: taille,
          );
        }),
      ),
    );
  }
}
