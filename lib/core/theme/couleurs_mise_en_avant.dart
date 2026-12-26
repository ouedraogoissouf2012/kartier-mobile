import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

/// Jetons de couleur d'une mise en avant (« Meilleure correspondance », #17) : un fond, et le
/// contenu (texte et icône) posé dessus, lisible à au moins 4,5:1 (WCAG AA) dans les deux thèmes.
///
/// Le fond est le `primaryContainer` de chaque thème (terracotta clair, cyan profond), pour rester
/// dans la famille de la marque. Le contenu ne peut pas être `onPrimaryContainer` en thème clair :
/// #C0622A sur #F9D5BC ne fait que 3,04:1 (palette claire suivie par #43). Il est donc assombri en
/// brun terracotta. Contrastes (`test/core/theme/couleurs_mise_en_avant_test.dart`) : clair
/// 6,81:1, sombre 6,68:1.
///
/// Lus par `CouleursMiseEnAvant.de(Theme.of(context))`, jamais en dur dans un widget.
@immutable
class CouleursMiseEnAvant extends ThemeExtension<CouleursMiseEnAvant> with EquatableMixin {
  const CouleursMiseEnAvant({required this.fond, required this.contenu});

  final Color fond;

  /// Texte et icônes posés sur [fond].
  final Color contenu;

  /// Thème clair : terracotta pâle (`primaryContainer`), brun terracotta.
  static const clair = CouleursMiseEnAvant(fond: Color(0xFFF9D5BC), contenu: Color(0xFF7C2D12));

  /// Thème sombre : cyan profond (`primaryContainer`), cyan électrique (`primary`).
  static const sombre = CouleursMiseEnAvant(fond: Color(0xFF003D4D), contenu: Color(0xFF00D4FF));

  /// Les jetons de [theme] ; à défaut (thème construit sans eux), ceux de sa luminosité, pour
  /// qu'un contenu ne soit jamais peint illisible.
  static CouleursMiseEnAvant de(ThemeData theme) =>
      theme.extension<CouleursMiseEnAvant>() ?? (theme.brightness == Brightness.dark ? sombre : clair);

  @override
  CouleursMiseEnAvant copyWith({Color? fond, Color? contenu}) =>
      CouleursMiseEnAvant(fond: fond ?? this.fond, contenu: contenu ?? this.contenu);

  @override
  CouleursMiseEnAvant lerp(covariant ThemeExtension<CouleursMiseEnAvant>? other, double t) {
    if (other is! CouleursMiseEnAvant) return this;
    return CouleursMiseEnAvant(
      fond: Color.lerp(fond, other.fond, t)!,
      contenu: Color.lerp(contenu, other.contenu, t)!,
    );
  }

  @override
  List<Object?> get props => [fond, contenu];
}
