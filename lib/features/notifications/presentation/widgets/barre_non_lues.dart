import 'package:flutter/material.dart';

/// En tête de liste : nombre de non lues et « Tout marquer comme lu ».
///
/// Pendant le marquage, l'action est désactivée et montre sa progression : un second appui
/// n'envoie rien. Elle l'est aussi pendant une actualisation, dont la réponse écraserait le
/// marquage.
class BarreNonLues extends StatelessWidget {
  const BarreNonLues({
    super.key,
    required this.nonLues,
    required this.marquageEnCours,
    required this.onToutMarquerLu,
  });

  final int nonLues;
  final bool marquageEnCours;

  /// `null` quand l'action est indisponible (opération en cours).
  final VoidCallback? onToutMarquerLu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
      // Au texte agrandi, l'action passe sous le compteur au lieu de déborder.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(
            nonLues == 1 ? '1 non lue' : '$nonLues non lues',
            style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.onSurface),
          ),
          TextButton.icon(
            onPressed: onToutMarquerLu,
            icon: marquageEnCours
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.done_all_rounded),
            label: const Text('Tout marquer comme lu'),
          ),
        ],
      ),
    );
  }
}
