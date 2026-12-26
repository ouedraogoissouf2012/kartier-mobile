import 'package:flutter/material.dart';

import '../../../../core/theme/couleurs_statut.dart';
import '../libelles_kyc.dart';

/// Couple fond / contenu d'un ton, lisible (AA) dans les deux thèmes : jetons `CouleursStatut`.
(Color fond, Color contenu) couleursDuTon(ThemeData theme, TonKyc ton) {
  final statut = CouleursStatut.de(theme);
  return switch (ton) {
    TonKyc.succes => (statut.fondSucces, statut.contenuSucces),
    TonKyc.attention => (statut.fondAttention, statut.contenuAttention),
    TonKyc.danger => (statut.fondDanger, statut.contenuDanger),
  };
}
