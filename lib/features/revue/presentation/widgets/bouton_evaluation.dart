import 'package:flutter/material.dart';

import '../demande_evaluee.dart';
import '../views/feuille_revue.dart';

/// Ouvre l'évaluation d'une demande terminée depuis sa carte, côté client comme côté prestataire.
/// Le libellé reste neutre : selon le serveur, la feuille propose de noter, montre l'attente de
/// l'autre partie ou les notes révélées.
class BoutonEvaluation extends StatelessWidget {
  const BoutonEvaluation({super.key, required this.demande});

  final DemandeEvaluee demande;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () => ouvrirFeuilleRevue(context, demande),
      icon: const Icon(Icons.star_outline_rounded),
      label: const Text('Évaluation'),
    );
  }
}
