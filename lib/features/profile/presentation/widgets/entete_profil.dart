import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../trust_score/presentation/viewmodels/trust_score_cubit.dart';
import '../../../trust_score/presentation/widgets/badge_trust_score.dart';
import '../../domain/entities/prestataire_profile.dart';
import '../formatage_profil.dart';

/// En-tête du profil prestataire : avatar, nom, quartier, avis révélés, badge du Trust Score et
/// badge « Compte vérifié », sur un dégradé des conteneurs primaire et secondaire du thème (même langage
/// visuel que `HeroAuth`). Les textes sont en `onSurface`, lisibles (≥ 4,5:1) sur tout le
/// dégradé dans les deux thèmes.
class EnteteProfil extends StatelessWidget {
  const EnteteProfil({super.key, required this.profil, this.onModifier});

  final PrestataireProfile profil;

  /// Fourni sur mon propre profil seulement : affiche « Modifier mon profil ».
  final VoidCallback? onModifier;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final textes = theme.textTheme;
    final quartier = profil.quartierNom;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [couleurs.primaryContainer, couleurs.secondaryContainer],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 12, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Avatar(nom: profil.nom, photoUrl: profil.photoUrl),
                  const Spacer(),
                  if (onModifier != null)
                    IconButton(
                      onPressed: onModifier,
                      tooltip: 'Modifier mon profil',
                      color: couleurs.onSurface,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        profil.nom,
                        style: textes.headlineLarge?.copyWith(color: couleurs.onSurface),
                      ),
                    ),
                    if (quartier != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          ExcludeSemantics(
                            child: Icon(Icons.place_outlined, size: 18, color: couleurs.onSurface),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              quartier,
                              style: textes.bodyLarge?.copyWith(color: couleurs.onSurface),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _Pastille(
                          icone: Icons.star_rounded,
                          couleurIcone: couleurs.secondary,
                          texte: FormatageProfil.resumeAvis(
                            noteMoyenne: profil.noteMoyenne,
                            nbEvaluations: profil.nbEvaluations,
                          ),
                        ),
                        const BadgeTrustScoreProfil(),
                        const BadgeCompteVerifie(),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Badge du Trust Score (#10), affiché dès que le score est lu, qu'il soit calculé ou non :
/// ni pendant sa lecture, ni s'il a échoué (la carte « Score de confiance » dit alors
/// pourquoi). Jamais un niveau sans score lu.
class BadgeTrustScoreProfil extends StatelessWidget {
  const BadgeTrustScoreProfil({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TrustScoreCubit, TrustScoreState>(
      builder: (context, etat) => switch (etat) {
        TrustScoreLoaded(:final trustScore) => BadgeTrustScore(apercu: trustScore.apercu),
        _ => const SizedBox.shrink(),
      },
    );
  }
}

/// « Compte vérifié », affiché seulement quand le Trust Score lu l'affirme (métrique
/// VERIFICATION) : ni pendant sa lecture, ni s'il a échoué. Ce n'est pas encore la
/// certification issue du KYC (backend #38).
class BadgeCompteVerifie extends StatelessWidget {
  const BadgeCompteVerifie({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TrustScoreCubit, TrustScoreState>(
      builder: (context, etat) {
        final verifie = etat is TrustScoreLoaded && etat.trustScore.compteVerifie == true;
        if (!verifie) return const SizedBox.shrink();
        return _Pastille(
          icone: Icons.verified_rounded,
          couleurIcone: Theme.of(context).colorScheme.onPrimaryContainer,
          texte: 'Compte vérifié',
          libelleSemantique: 'Compte vérifié par l’équipe Kartier',
        );
      },
    );
  }
}

class _Pastille extends StatelessWidget {
  const _Pastille({
    required this.icone,
    required this.couleurIcone,
    required this.texte,
    this.libelleSemantique,
  });

  final IconData icone;
  final Color couleurIcone;
  final String texte;
  final String? libelleSemantique;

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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: Icon(icone, size: 18, color: couleurIcone)),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                texte,
                semanticsLabel: libelleSemantique,
                style: theme.textTheme.labelLarge?.copyWith(color: couleurs.onSurface),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.nom, required this.photoUrl});

  final String nom;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final photo = photoUrl;

    // Décoratif : le nom est écrit juste en dessous.
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: 40,
        backgroundColor: couleurs.surface,
        // Photo injoignable ou invalide : les initiales (enfant) restent affichées.
        foregroundImage: photo == null ? null : NetworkImage(photo),
        onForegroundImageError: photo == null ? null : (_, __) {},
        child: Text(
          FormatageProfil.initialesDe(nom),
          style: theme.textTheme.headlineMedium?.copyWith(color: couleurs.onSurface),
        ),
      ),
    );
  }
}
