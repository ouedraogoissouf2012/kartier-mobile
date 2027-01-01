import 'package:flutter/material.dart';

/// Actions du profil public, toujours visibles en bas de l'écran : « Contacter » d'abord, en
/// bouton plein (l'action principale), puis « Faire une demande ». Pleine largeur l'une sous
/// l'autre : aucun libellé tronqué, même en texte agrandi.
class BarreActionsProfil extends StatelessWidget {
  const BarreActionsProfil({
    super.key,
    required this.onContacter,
    required this.onDemander,
    this.contactEnCours = false,
  });

  final VoidCallback onContacter;
  final VoidCallback onDemander;

  /// Une conversation est en cours d'ouverture (#21) : « Contacter » est inactif et montre une
  /// progression, pour qu'un second appui n'ouvre rien de plus. « Faire une demande » reste
  /// disponible.
  final bool contactEnCours;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;

    return Material(
      color: couleurs.surface,
      elevation: 8,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              onPressed: contactEnCours ? null : onContacter,
              icon: contactEnCours
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        semanticsLabel: 'Ouverture de la conversation',
                      ),
                    )
                  : const Icon(Icons.chat_bubble_outline_rounded),
              label: const Text('Contacter'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onDemander,
              icon: const Icon(Icons.send_outlined),
              label: const Text('Faire une demande'),
            ),
          ],
        ),
      ),
    );
  }
}
