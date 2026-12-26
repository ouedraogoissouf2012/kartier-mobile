import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Onde de l'enregistrement en cours : une barre par niveau sonore (de 0 à 1), la plus récente à
/// droite. Décorative : le chronomètre porte l'information pour les lecteurs d'écran.
class OndeSonore extends StatelessWidget {
  const OndeSonore({super.key, required this.niveaux, required this.couleur, this.barres = 40, this.hauteur = 32});

  final List<double> niveaux;
  final Color couleur;

  /// Nombre de barres dessinées (les niveaux manquants, au début, sont des barres au repos).
  final int barres;
  final double hauteur;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          height: hauteur,
          child: CustomPaint(
            size: Size.infinite,
            painter: PeintreOnde(niveaux: niveaux, couleur: couleur, barres: barres),
          ),
        ),
      );
}

class PeintreOnde extends CustomPainter {
  PeintreOnde({required this.niveaux, required this.couleur, required this.barres});

  final List<double> niveaux;
  final Color couleur;
  final int barres;

  /// Hauteur d'une barre au silence : l'onde reste visible.
  static const hauteurMin = 2.0;

  /// Hauteurs dessinées, de gauche à droite, pour une zone de [hauteur] : les [barres] derniers niveaux,
  /// alignés à droite.
  List<double> hauteurs(double hauteur) {
    final visibles = niveaux.length > barres ? niveaux.sublist(niveaux.length - barres) : niveaux;
    return [
      for (var i = 0; i < barres - visibles.length; i++) hauteurMin,
      for (final niveau in visibles) math.max(hauteurMin, niveau.clamp(0.0, 1.0) * hauteur),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (barres <= 0 || size.width <= 0) return;
    final pas = size.width / barres;
    final largeur = math.max(1.0, pas * 0.6);
    final pinceau = Paint()..color = couleur;
    final valeurs = hauteurs(size.height);
    for (var i = 0; i < valeurs.length; i++) {
      final centreX = pas * i + pas / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(centreX, size.height / 2), width: largeur, height: valeurs[i]),
          Radius.circular(largeur / 2),
        ),
        pinceau,
      );
    }
  }

  @override
  bool shouldRepaint(PeintreOnde ancien) =>
      ancien.couleur != couleur || ancien.barres != barres || !_memesNiveaux(ancien.niveaux, niveaux);

  static bool _memesNiveaux(List<double> a, List<double> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
