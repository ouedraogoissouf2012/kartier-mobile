import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/couleurs_statut.dart';
import 'lecture.dart';

/// Textes de l'indicateur hors ligne (#15).
abstract final class LibellesHorsLigne {
  static String titre(CauseIndisponibilite cause) => switch (cause) {
        CauseIndisponibilite.horsLigne => 'Hors ligne',
        CauseIndisponibilite.serveurIndisponible => 'Serveur indisponible',
      };

  /// « données du 26/12/2026 à 14:05 », à l'heure de l'appareil.
  static String donneesDu(DateTime enregistreLe) {
    final local = enregistreLe.toLocal();
    return 'données du ${DateFormat('dd/MM/yyyy').format(local)} à ${DateFormat('HH:mm').format(local)}';
  }

  /// « Hors ligne · données du 26/12/2026 à 14:05 ».
  static String resume(DuCache copie) => '${titre(copie.cause)} · ${donneesDu(copie.enregistreLe)}';

  static const actualiser = 'Actualiser';
}

/// Indicateur posé en tête d'un écran qui affiche la copie locale de ses données parce que le
/// serveur est indisponible (#15) : l'utilisateur sait qu'il lit des données peut-être périmées, et
/// de quand elles datent. Couleurs « attention » du thème (AA dans les deux thèmes).
class BandeauHorsLigne extends StatelessWidget {
  const BandeauHorsLigne({super.key, required this.copie, this.onActualiser});

  final DuCache copie;

  /// Relit les données ; bouton masqué si absent.
  final VoidCallback? onActualiser;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = CouleursStatut.de(theme);
    final actualiser = onActualiser;

    return Material(
      color: couleurs.fondAttention,
      child: SafeArea(
        top: false,
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              ExcludeSemantics(child: Icon(Icons.cloud_off_rounded, size: 20, color: couleurs.contenuAttention)),
              const SizedBox(width: 12),
              Expanded(
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  child: Text(
                    LibellesHorsLigne.resume(copie),
                    style: theme.textTheme.bodyMedium?.copyWith(color: couleurs.contenuAttention),
                  ),
                ),
              ),
              if (actualiser != null)
                TextButton(
                  onPressed: actualiser,
                  style: TextButton.styleFrom(foregroundColor: couleurs.contenuAttention),
                  child: const Text(LibellesHorsLigne.actualiser),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
