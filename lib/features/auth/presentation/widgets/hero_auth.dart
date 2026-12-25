import 'package:flutter/material.dart';

/// En-tête des écrans d'authentification : marque, surtitre, titre et sous-titre sur un
/// dégradé des conteneurs primaire et secondaire du thème (terracotta → ambre en clair,
/// cyan → violet en sombre).
///
/// Les textes sont en `onSurface` : lisibles (≥ 4,5:1) sur tout le dégradé dans les deux
/// thèmes, ce que `onPrimaryContainer` n'assure pas en clair (≈ 3:1).
class HeroAuth extends StatelessWidget {
  const HeroAuth({
    super.key,
    required this.surtitre,
    required this.titre,
    required this.sousTitre,
  });

  final String surtitre;
  final String titre;
  final String sousTitre;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final textes = theme.textTheme;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [couleurs.primaryContainer, couleurs.secondaryContainer],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -90,
              right: -70,
              child: _CercleDecoratif(
                diametre: 240,
                couleur: couleurs.primary.withValues(alpha: 0.12),
              ),
            ),
            Positioned(
              bottom: -60,
              left: -50,
              child: _CercleDecoratif(
                diametre: 160,
                couleur: couleurs.surface.withValues(alpha: 0.25),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Marque(),
                    const SizedBox(height: 28),
                    _Surtitre(texte: surtitre),
                    const SizedBox(height: 14),
                    Semantics(
                      header: true,
                      child: Text(
                        titre,
                        style: textes.displayMedium?.copyWith(color: couleurs.onSurface),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      sousTitre,
                      style: textes.bodyLarge?.copyWith(color: couleurs.onSurface),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Marque extends StatelessWidget {
  const _Marque();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;

    return Row(
      children: [
        ExcludeSemantics(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: couleurs.primary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SizedBox.square(
              dimension: 40,
              child: Icon(Icons.location_city_rounded, color: couleurs.onPrimary, size: 22),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            'Kartier',
            style: theme.textTheme.titleLarge?.copyWith(
              color: couleurs.onSurface,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _Surtitre extends StatelessWidget {
  const _Surtitre({required this.texte});

  final String texte;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: couleurs.surface,
        borderRadius: BorderRadius.circular(40),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, size: 8, color: couleurs.primary),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                texte.toUpperCase(),
                semanticsLabel: texte,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: couleurs.onSurface,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CercleDecoratif extends StatelessWidget {
  const _CercleDecoratif({required this.diametre, required this.couleur});

  final double diametre;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(shape: BoxShape.circle, color: couleur),
      child: SizedBox.square(dimension: diametre),
    );
  }
}
