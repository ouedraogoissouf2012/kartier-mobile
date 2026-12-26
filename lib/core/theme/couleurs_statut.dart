import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

/// Jetons de couleur des statuts — succès, attention, danger — que le `ColorScheme` de Material
/// ne prévoit pas. Chaque statut est un couple : un fond, et le contenu (texte et icône) posé
/// dessus, lisible à au moins 4,5:1 (WCAG AA) dans les deux thèmes.
///
/// Les teintes prolongent celles de la palette (`KColors.success`, `warning`, `error` : vert
/// émeraude, ambre, rouge) en fonds pâles et contenus foncés pour le thème clair, en fonds
/// profonds et contenus clairs pour le thème sombre ; le couple « danger » clair est celui
/// d'`errorContainer` / `onErrorContainer`. Contrastes (`test/core/theme/couleurs_statut_test.dart`) :
/// clair 6,78 / 6,37 / 5,30:1 ; sombre 9,94 / 10,39 / 8,51:1.
///
/// Lus par `CouleursStatut.de(Theme.of(context))`, jamais en dur dans un widget.
@immutable
class CouleursStatut extends ThemeExtension<CouleursStatut> with EquatableMixin {
  const CouleursStatut({
    required this.fondSucces,
    required this.contenuSucces,
    required this.fondAttention,
    required this.contenuAttention,
    required this.fondDanger,
    required this.contenuDanger,
  });

  final Color fondSucces;

  /// Texte et icônes posés sur [fondSucces].
  final Color contenuSucces;

  final Color fondAttention;

  /// Texte et icônes posés sur [fondAttention].
  final Color contenuAttention;

  final Color fondDanger;

  /// Texte et icônes posés sur [fondDanger].
  final Color contenuDanger;

  /// Thème clair : fonds pâles (100), contenus foncés (700-800).
  static const clair = CouleursStatut(
    fondSucces: Color(0xFFD1FAE5),
    contenuSucces: Color(0xFF065F46),
    fondAttention: Color(0xFFFEF3C7),
    contenuAttention: Color(0xFF92400E),
    fondDanger: Color(0xFFFEE2E2),
    contenuDanger: Color(0xFFB91C1C),
  );

  /// Thème sombre : fonds profonds (950), contenus clairs (300).
  static const sombre = CouleursStatut(
    fondSucces: Color(0xFF022C22),
    contenuSucces: Color(0xFF6EE7B7),
    fondAttention: Color(0xFF451A03),
    contenuAttention: Color(0xFFFCD34D),
    fondDanger: Color(0xFF450A0A),
    contenuDanger: Color(0xFFFCA5A5),
  );

  /// Les jetons de [theme] ; à défaut (thème construit sans eux), ceux de sa luminosité, pour
  /// qu'un contenu ne soit jamais peint illisible.
  static CouleursStatut de(ThemeData theme) =>
      theme.extension<CouleursStatut>() ?? (theme.brightness == Brightness.dark ? sombre : clair);

  @override
  CouleursStatut copyWith({
    Color? fondSucces,
    Color? contenuSucces,
    Color? fondAttention,
    Color? contenuAttention,
    Color? fondDanger,
    Color? contenuDanger,
  }) =>
      CouleursStatut(
        fondSucces: fondSucces ?? this.fondSucces,
        contenuSucces: contenuSucces ?? this.contenuSucces,
        fondAttention: fondAttention ?? this.fondAttention,
        contenuAttention: contenuAttention ?? this.contenuAttention,
        fondDanger: fondDanger ?? this.fondDanger,
        contenuDanger: contenuDanger ?? this.contenuDanger,
      );

  @override
  CouleursStatut lerp(covariant ThemeExtension<CouleursStatut>? other, double t) {
    if (other is! CouleursStatut) return this;
    return CouleursStatut(
      fondSucces: Color.lerp(fondSucces, other.fondSucces, t)!,
      contenuSucces: Color.lerp(contenuSucces, other.contenuSucces, t)!,
      fondAttention: Color.lerp(fondAttention, other.fondAttention, t)!,
      contenuAttention: Color.lerp(contenuAttention, other.contenuAttention, t)!,
      fondDanger: Color.lerp(fondDanger, other.fondDanger, t)!,
      contenuDanger: Color.lerp(contenuDanger, other.contenuDanger, t)!,
    );
  }

  @override
  List<Object?> get props =>
      [fondSucces, contenuSucces, fondAttention, contenuAttention, fondDanger, contenuDanger];
}
