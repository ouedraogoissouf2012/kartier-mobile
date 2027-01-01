import 'package:flutter/material.dart';

import '../../domain/entities/pertinence_matching.dart';
import '../../domain/entities/service_offert.dart';
import 'explication_pertinence.dart';
import 'libelles_pertinence.dart';

/// Pertinence d'un résultat sur sa carte (« Pertinence 71/100 ») : un bouton qui ouvre
/// l'explication du classement (#17). Sur mobile, une infobulle (appui long) serait introuvable
/// et inaccessible au lecteur d'écran : l'explication s'ouvre d'un toucher, dans une feuille.
///
/// Couleurs neutres de la surface du thème (`surfaceContainerHighest` / `onSurface`), lisibles
/// dans les deux thèmes ; cible tactile d'au moins 48 dp ; le libellé passe à la ligne quand le
/// texte est agrandi.
class BoutonPertinence extends StatelessWidget {
  const BoutonPertinence({
    super.key,
    required this.service,
    required this.pertinence,
    required this.meilleureCorrespondance,
  });

  final ServiceOffert service;
  final PertinenceMatching pertinence;

  /// Le résultat est l'une des meilleures correspondances de la recherche : l'explication le dit.
  final bool meilleureCorrespondance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;

    return TextButton.icon(
      onPressed: () => ouvrirExplicationPertinence(
        context,
        service: service,
        pertinence: pertinence,
        meilleureCorrespondance: meilleureCorrespondance,
      ),
      style: TextButton.styleFrom(
        foregroundColor: couleurs.onSurface,
        backgroundColor: couleurs.surfaceContainerHighest,
        side: BorderSide(color: couleurs.outline),
        shape: const StadiumBorder(),
        minimumSize: const Size(0, 36),
        // Visuel de 36 dp, cible tactile de 48 dp (aucune densité compacte : elle la réduirait à 40).
        tapTargetSize: MaterialTapTargetSize.padded,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        textStyle: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      icon: const Icon(Icons.info_outline_rounded, size: 16),
      label: Text(
        LibellesPertinence.bouton(pertinence),
        semanticsLabel: LibellesPertinence.boutonSemantique(pertinence),
      ),
    );
  }
}
