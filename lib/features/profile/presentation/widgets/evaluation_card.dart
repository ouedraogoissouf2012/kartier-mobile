import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/entities/prestataire_profile.dart';
import '../formatage_profil.dart';
import 'rating_bar.dart';

/// Un avis révélé : auteur, date, note (étoiles et écrite) et commentaire éventuel.
class EvaluationCard extends StatelessWidget {
  final Evaluation eval;

  const EvaluationCard({super.key, required this.eval});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final textes = theme.textTheme;
    final commentaire = eval.commentaire;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  // `onSurface` sur `surfaceContainerHighest` : lisible dans les deux thèmes, ce
                  // que `onSecondaryContainer` n'assure pas en sombre (≈ 3,6:1).
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: couleurs.surfaceContainerHighest,
                    child: Text(
                      FormatageProfil.initialesDe(eval.evaluateurNom),
                      style: textes.labelLarge?.copyWith(color: couleurs.onSurface),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(eval.evaluateurNom, style: textes.titleSmall),
                      Text(
                        DateFormat('dd/MM/yyyy').format(eval.createdAt),
                        style: textes.bodySmall?.copyWith(color: couleurs.onSurface),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                RatingBar(note: eval.note.toDouble()),
                Text(
                  '${eval.note}/5',
                  semanticsLabel: 'Note : ${eval.note} sur 5',
                  style: textes.labelLarge?.copyWith(color: couleurs.onSurface),
                ),
              ],
            ),
            if (commentaire != null && commentaire.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(commentaire, style: textes.bodyMedium?.copyWith(color: couleurs.onSurface)),
            ],
          ],
        ),
      ),
    );
  }
}
