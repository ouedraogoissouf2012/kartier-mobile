import 'package:flutter/material.dart';

import '../../domain/entities/pertinence_matching.dart';
import '../../domain/entities/service_offert.dart';
import 'libelles_pertinence.dart';

/// Ouvre l'explication de la pertinence de [service] dans une feuille (bottom sheet) : l'équivalent
/// mobile de l'infobulle demandée par #17 et du « Pourquoi ce classement ? » du web (#36).
Future<void> ouvrirExplicationPertinence(
  BuildContext context, {
  required ServiceOffert service,
  required PertinenceMatching pertinence,
  required bool meilleureCorrespondance,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => ExplicationPertinence(
        service: service,
        pertinence: pertinence,
        meilleureCorrespondance: meilleureCorrespondance,
      ),
    );

/// Pourquoi ce résultat est classé ainsi : la pertinence calculée par le serveur, puis chaque
/// critère qu'il a renvoyé, dans son ordre, avec ce qu'il a mesuré et les points apportés. Rien
/// n'est recalculé.
///
/// Textes en `onSurface` sur la surface de la feuille, critères sur `surfaceContainerHighest` :
/// lisibles dans les deux thèmes. Une ligne est lue d'un bloc par le lecteur d'écran (critère,
/// fait, points en toutes lettres). Le contenu défile quand le texte est agrandi.
class ExplicationPertinence extends StatelessWidget {
  const ExplicationPertinence({
    super.key,
    required this.service,
    required this.pertinence,
    required this.meilleureCorrespondance,
  });

  final ServiceOffert service;
  final PertinenceMatching pertinence;
  final bool meilleureCorrespondance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textes = theme.textTheme;
    final encre = theme.colorScheme.onSurface;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            header: true,
            child: Text(
              LibellesPertinence.titreExplication,
              style: textes.titleLarge?.copyWith(color: encre, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            LibellesPertinence.enTete(pertinence),
            semanticsLabel: LibellesPertinence.enTeteSemantique(pertinence),
            style: textes.titleMedium?.copyWith(color: encre, fontWeight: FontWeight.w600),
          ),
          if (meilleureCorrespondance) ...[
            const SizedBox(height: 8),
            Text(LibellesPertinence.sensMeilleureCorrespondance, style: textes.bodyMedium?.copyWith(color: encre)),
          ],
          const SizedBox(height: 12),
          Text(LibellesPertinence.introduction, style: textes.bodyMedium?.copyWith(color: encre)),
          const SizedBox(height: 8),
          for (final mesure in pertinence.mesures)
            _LigneCritere(mesure: mesure, pertinence: pertinence, service: service),
          const SizedBox(height: 8),
          Text(LibellesPertinence.departage, style: textes.bodySmall?.copyWith(color: encre)),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              style: TextButton.styleFrom(foregroundColor: encre),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Fermer'),
            ),
          ),
        ],
      ),
    );
  }
}

class _LigneCritere extends StatelessWidget {
  const _LigneCritere({required this.mesure, required this.pertinence, required this.service});

  final MesureCritereMatching mesure;
  final PertinenceMatching pertinence;
  final ServiceOffert service;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textes = theme.textTheme;
    final encre = theme.colorScheme.onSurface;
    final fait = LibellesPertinence.fait(mesure, pertinence: pertinence, service: service);

    return Semantics(
      container: true,
      excludeSemantics: true,
      label: LibellesPertinence.ligneSemantique(mesure, pertinence: pertinence, service: service),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              // Toute la largeur : le Wrap peut pousser les points à droite (spaceBetween), et les passe
              // sous le nom du critère quand la place manque.
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text(
                      LibellesPertinence.critere(mesure.critere),
                      style: textes.titleSmall?.copyWith(color: encre, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      LibellesPertinence.points(mesure),
                      style: textes.labelLarge?.copyWith(color: encre, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                if (fait != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    fait,
                    style: textes.bodySmall?.copyWith(
                      color: encre,
                      fontStyle: mesure.neutre ? FontStyle.italic : FontStyle.normal,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
