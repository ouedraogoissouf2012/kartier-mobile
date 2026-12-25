import 'package:flutter/material.dart';

/// Bandeau d'échec d'un envoi (connexion, inscription), annoncé par les lecteurs d'écran
/// dès son apparition. Une action facultative propose la suite logique (ex. « Se connecter »
/// quand l'email est déjà utilisé).
class BandeauErreurAuth extends StatelessWidget {
  const BandeauErreurAuth({
    super.key,
    required this.message,
    this.libelleAction,
    this.onAction,
  }) : assert((libelleAction == null) == (onAction == null),
            'une action a toujours un libellé, et inversement');

  final String message;
  final String? libelleAction;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final libelle = libelleAction;

    return Semantics(
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: couleurs.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.error_outline_rounded, color: couleurs.onErrorContainer),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      message,
                      style: theme.textTheme.bodyMedium?.copyWith(color: couleurs.onErrorContainer),
                    ),
                  ),
                ],
              ),
              if (libelle != null)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: onAction,
                    // Le texte `primary` du thème n'est pas lisible sur `errorContainer`.
                    style: TextButton.styleFrom(foregroundColor: couleurs.onErrorContainer),
                    child: Text(libelle),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
