import 'package:flutter/material.dart';

import '../libelles_kyc.dart';
import 'couleurs_kyc.dart';

/// Explication d'un échec (photo, envoi), à l'endroit de l'action. Zone « live » : les lecteurs
/// d'écran la lisent dès qu'elle paraît. [action] propose l'issue quand il y en a une (réglages).
class BandeauKyc extends StatelessWidget {
  const BandeauKyc({super.key, required this.message, required this.ton, this.action});

  final String message;
  final TonKyc ton;
  final ({String libelle, VoidCallback onPressed})? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (fond, contenu) = couleursDuTon(theme, ton);
    final action = this.action;
    final icone = switch (ton) {
      TonKyc.succes => Icons.check_circle_outline_rounded,
      TonKyc.attention => Icons.info_outline_rounded,
      TonKyc.danger => Icons.error_outline_rounded,
    };

    return DecoratedBox(
      decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              container: true,
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(child: Icon(icone, color: contenu)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(message, style: theme.textTheme.bodyMedium?.copyWith(color: contenu))),
                ],
              ),
            ),
            if (action != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: contenu),
                  onPressed: action.onPressed,
                  icon: const Icon(Icons.settings_outlined),
                  label: Text(action.libelle),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
