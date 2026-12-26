import 'package:flutter/material.dart';

import '../../../profile/presentation/widgets/rating_bar.dart';
import '../../domain/entities/revue_demande.dart';
import '../libelles_revue.dart';

/// Une note de la revue : son titre (« Votre note », « Note de votre prestataire »), les étoiles et
/// la note écrite, le commentaire éventuel. Annoncée d'un bloc par les lecteurs d'écran
/// (« Votre note, 4 sur 5, Travail soigné »).
class BlocNote extends StatelessWidget {
  const BlocNote({super.key, required this.titre, required this.note});

  final String titre;
  final NoteRevue note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final textes = theme.textTheme;
    final commentaire = note.commentaire;

    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: couleurs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titre, style: textes.titleSmall?.copyWith(color: couleurs.onSurface)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  RatingBar(note: note.note.toDouble()),
                  Text(
                    LibellesRevue.noteSur5(note.note),
                    semanticsLabel: LibellesRevue.noteSemantique(note.note),
                    style: textes.labelLarge?.copyWith(color: couleurs.onSurface),
                  ),
                ],
              ),
              if (commentaire != null && commentaire.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(commentaire, style: textes.bodyMedium?.copyWith(color: couleurs.onSurface)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
