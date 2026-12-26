import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/cause_echec_chargement.dart';
import '../../domain/entities/trust_score.dart';
import '../libelles_trust_score.dart';
import '../viewmodels/trust_score_cubit.dart';
import 'jauge_trust_score.dart';

/// Carte « Score de confiance » d'un profil prestataire, branchée sur le [TrustScoreCubit]
/// fourni par la page : chargement, score (ou son absence) expliqué critère par critère,
/// échec avec nouvelle tentative quand elle a un sens.
class SectionTrustScore extends StatelessWidget {
  const SectionTrustScore({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: BlocBuilder<TrustScoreCubit, TrustScoreState>(
          builder: (context, etat) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text('Score de confiance', style: Theme.of(context).textTheme.titleLarge),
              ),
              const SizedBox(height: 16),
              switch (etat) {
                TrustScoreInitial() || TrustScoreLoading() => const _Chargement(),
                TrustScoreLoaded(:final trustScore) => _Score(trustScore: trustScore),
                TrustScoreError(:final cause) => _Echec(cause: cause),
              },
            ],
          ),
        ),
      ),
    );
  }
}

class _Chargement extends StatelessWidget {
  const _Chargement();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 3),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text('Calcul du score de confiance…', style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}

class _Score extends StatelessWidget {
  const _Score({required this.trustScore});

  final TrustScore trustScore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textes = theme.textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: JaugeTrustScore(score: trustScore.score)),
        const SizedBox(height: 16),
        Text(
          LibellesTrustScore.explication(trustScore),
          textAlign: TextAlign.center,
          style: textes.bodyMedium?.copyWith(color: theme.colorScheme.onSurface),
        ),
        // Les niveaux du badge (#10) sont une lecture du score par l'application : leurs
        // seuils sont dits là où le score s'explique.
        if (trustScore.estCalcule) ...[
          const SizedBox(height: 8),
          Text(
            LibellesTrustScore.reperesNiveaux,
            textAlign: TextAlign.center,
            style: textes.bodySmall?.copyWith(color: theme.colorScheme.onSurface),
          ),
        ],
        const SizedBox(height: 20),
        const Divider(),
        const SizedBox(height: 16),
        Text('Ce qui compose le score', style: textes.titleMedium),
        const SizedBox(height: 4),
        for (final facteur in trustScore.facteurs) _LigneFacteur(facteur: facteur),
      ],
    );
  }
}

class _LigneFacteur extends StatelessWidget {
  const _LigneFacteur({required this.facteur});

  final FacteurTrustScore facteur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final textes = theme.textTheme;
    final valeur = facteur.valeur;
    final barre = valeur != null && facteur.critere != CritereTrustScore.verification;

    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              children: [
                Text(LibellesTrustScore.critere(facteur.critere), style: textes.titleSmall),
                Text(
                  LibellesTrustScore.poids(facteur.poids),
                  style: textes.bodySmall?.copyWith(color: couleurs.onSurface),
                ),
              ],
            ),
            if (barre) ...[
              const SizedBox(height: 8),
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: valeur / 100,
                    minHeight: 6,
                    color: couleurs.onPrimaryContainer,
                    backgroundColor: couleurs.outline,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              LibellesTrustScore.detail(facteur),
              style: textes.bodySmall?.copyWith(color: couleurs.onSurface),
            ),
          ],
        ),
      ),
    );
  }
}

class _Echec extends StatelessWidget {
  const _Echec({required this.cause});

  final CauseEchecChargement cause;

  String get _message => switch (cause) {
        CauseEchecChargement.horsLigne => 'Score de confiance indisponible hors connexion.',
        CauseEchecChargement.introuvable => 'Ce compte n’a pas de score de confiance.',
        CauseEchecChargement.inconnue => 'Le score de confiance n’a pas pu être chargé.',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          liveRegion: true,
          child: Text(
            _message,
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface),
          ),
        ),
        if (cause.peutReessayer) ...[
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: () => context.read<TrustScoreCubit>().recharger(),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Réessayer'),
            ),
          ),
        ],
      ],
    );
  }
}
