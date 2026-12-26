import 'package:flutter/material.dart';

import '../../domain/entities/prestataire_profile.dart';

/// « Mes statistiques », sur mon propre profil seulement : compteurs tels que le serveur les
/// donne (`GET /users/me/stats`), sans code couleur qui jugerait l'activité.
class StatistiquesPrestataire extends StatelessWidget {
  const StatistiquesPrestataire({super.key, required this.stats});

  final PrestataireStats stats;

  static const _espacement = 12.0;

  @override
  Widget build(BuildContext context) {
    final tuiles = [
      ('Demandes', '${stats.totalDemandes}'),
      ('Acceptées', '${stats.demandesAcceptees}'),
      ('Terminées', '${stats.demandesTerminees}'),
      ('Refusées', '${stats.demandesRefusees}'),
      ('Taux d’acceptation', '${stats.tauxAcceptation} %'),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text('Mes statistiques', style: Theme.of(context).textTheme.titleLarge),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, contraintes) {
                final colonnes = contraintes.maxWidth >= 420 ? 3 : 2;
                final largeur = (contraintes.maxWidth - (colonnes - 1) * _espacement) / colonnes;
                return Wrap(
                  spacing: _espacement,
                  runSpacing: _espacement,
                  children: [
                    for (final (libelle, valeur) in tuiles)
                      SizedBox(width: largeur, child: _Tuile(libelle: libelle, valeur: valeur)),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Tuile extends StatelessWidget {
  const _Tuile({required this.libelle, required this.valeur});

  final String libelle;
  final String valeur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;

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
              Text(valeur, style: theme.textTheme.headlineMedium?.copyWith(color: couleurs.onSurface)),
              const SizedBox(height: 2),
              Text(libelle, style: theme.textTheme.bodySmall?.copyWith(color: couleurs.onSurface)),
            ],
          ),
        ),
      ),
    );
  }
}
