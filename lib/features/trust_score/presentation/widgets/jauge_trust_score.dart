import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../libelles_trust_score.dart';

/// Jauge circulaire du Trust Score : un arc proportionnel au score (sur 100) et le score au
/// centre. Sans score (nouveau prestataire), l'arc reste vide et le centre affiche un tiret.
///
/// L'arc est en `onPrimaryContainer` : visible (≥ 3:1) sur une carte dans les deux thèmes,
/// ce que `primary` n'assure pas en clair. Le score est aussi écrit : l'arc ne porte jamais
/// seul l'information.
class JaugeTrustScore extends StatelessWidget {
  const JaugeTrustScore({super.key, required this.score, this.diametre = 132});

  /// De 0 à 100, ou `null` s'il n'est pas encore calculé.
  final int? score;
  final double diametre;

  static const _epaisseur = 12.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final textes = theme.textTheme;
    final valeur = score;

    // Nœud sémantique propre : une `Card` absorberait sinon ce libellé dans le sien.
    return Semantics(
      container: true,
      label: LibellesTrustScore.jauge(valeur),
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: diametre,
          child: CustomPaint(
            painter: PeintreJaugeTrustScore(
              progression: (valeur ?? 0) / 100,
              couleurPiste: couleurs.outline,
              couleurValeur: couleurs.onPrimaryContainer,
              epaisseur: _epaisseur,
            ),
            child: Padding(
              padding: const EdgeInsets.all(_epaisseur + 10),
              // Texte agrandi : le score se réduit pour rester dans le cercle.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      valeur?.toString() ?? '—',
                      style: textes.displayMedium?.copyWith(color: couleurs.onSurface),
                    ),
                    if (valeur != null)
                      Text('/ 100', style: textes.labelLarge?.copyWith(color: couleurs.onSurface)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Peint la piste complète puis l'arc de valeur, depuis le haut, dans le sens horaire.
class PeintreJaugeTrustScore extends CustomPainter {
  const PeintreJaugeTrustScore({
    required this.progression,
    required this.couleurPiste,
    required this.couleurValeur,
    required this.epaisseur,
  });

  /// Part de l'arc à remplir, de 0 à 1.
  final double progression;
  final Color couleurPiste;
  final Color couleurValeur;
  final double epaisseur;

  @override
  void paint(Canvas canvas, Size size) {
    final cadre = (Offset.zero & size).deflate(epaisseur / 2);
    final trait = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = epaisseur
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(cadre, 0, 2 * math.pi, false, trait..color = couleurPiste);
    final part = progression.clamp(0.0, 1.0);
    if (part > 0) {
      canvas.drawArc(cadre, -math.pi / 2, 2 * math.pi * part, false, trait..color = couleurValeur);
    }
  }

  @override
  bool shouldRepaint(PeintreJaugeTrustScore ancien) =>
      ancien.progression != progression ||
      ancien.couleurPiste != couleurPiste ||
      ancien.couleurValeur != couleurValeur ||
      ancien.epaisseur != epaisseur;
}
