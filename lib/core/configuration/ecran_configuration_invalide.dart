import 'package:flutter/material.dart';

import 'configuration_serveur_invalide.dart';

/// Seul écran d'une application dont l'adresse du serveur est invalide (#22) : elle s'arrête ici, explicitement,
/// sans contacter aucun serveur.
///
/// Application à part entière (racine passée à `runApp`) : rien de ce qui suit la configuration au démarrage
/// (dépendances, thème Kartier et ses polices téléchargées, routeur) n'est requis pour l'afficher.
class EcranConfigurationInvalide extends StatelessWidget {
  const EcranConfigurationInvalide({super.key, required this.erreur});

  final ConfigurationServeurInvalide erreur;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kartier',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFFE07B39)),
      darkTheme: ThemeData(colorSchemeSeed: const Color(0xFFE07B39), brightness: Brightness.dark),
      home: Builder(builder: (context) {
        final theme = Theme.of(context);
        return Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(child: Icon(Icons.cloud_off_outlined, size: 48, color: theme.colorScheme.error)),
                  const SizedBox(height: 16),
                  Semantics(
                    container: true,
                    header: true,
                    child: Text('Kartier ne peut pas démarrer', style: theme.textTheme.headlineSmall),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'L’adresse du serveur de cette version de l’application est invalide : elle ne contactera aucun '
                    'serveur tant qu’elle n’aura pas été reconstruite avec une adresse correcte.',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 24),
                  Text('Détail pour l’équipe technique', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  SelectableText(erreur.message, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}
