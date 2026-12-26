import 'package:flutter/material.dart';

import '../../domain/entities/dossier_kyc.dart';
import '../../domain/entities/statut_kyc.dart';
import '../libelles_kyc.dart';
import 'couleurs_kyc.dart';

/// Où en est la vérification d'identité : titre, explication datée et, pour un refus, le motif écrit
/// par l'administrateur. Le statut se lit à la fois par l'icône, la couleur et le texte.
class CarteStatutKyc extends StatelessWidget {
  const CarteStatutKyc({super.key, required this.dossier, this.versHeureLocale = heureLocaleDeLAppareil});

  final DossierKyc dossier;
  final DateTime Function(DateTime instant) versHeureLocale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (fond, contenu) = couleursDuTon(theme, LibellesKyc.tonStatut(dossier.statut));
    final motif = dossier.motifRefus;
    final icone = switch (dossier.statut) {
      StatutKyc.nonSoumis => Icons.badge_outlined,
      StatutKyc.enAttente => Icons.hourglass_top_rounded,
      StatutKyc.validee => Icons.verified_user_rounded,
      StatutKyc.refusee => Icons.error_outline_rounded,
    };

    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ExcludeSemantics(child: Icon(icone, color: contenu)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        LibellesKyc.titreStatut(dossier.statut),
                        style: theme.textTheme.titleMedium?.copyWith(color: contenu, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                LibellesKyc.descriptionStatut(dossier, versHeureLocale: versHeureLocale),
                style: theme.textTheme.bodyMedium?.copyWith(color: contenu),
              ),
              if (motif != null) ...[
                const SizedBox(height: 12),
                Text(
                  LibellesKyc.titreMotif,
                  style: theme.textTheme.labelLarge?.copyWith(color: contenu, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(motif, style: theme.textTheme.bodyMedium?.copyWith(color: contenu)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
