import 'package:flutter/material.dart';
import '../../domain/entities/demande.dart';
import 'package:kartier_mobile/main.dart'; // KColors

class StatutChip extends StatelessWidget {
  final StatutDemande statut;

  const StatutChip({super.key, required this.statut});

  @override
  Widget build(BuildContext context) {
    final (color, bg) = switch (statut) {
      StatutDemande.ouverte  => (KColors.statutOuverte,  KColors.statutOuverteBg),
      StatutDemande.enCours  => (KColors.statutEnCours,  KColors.statutEnCoursBg),
      StatutDemande.terminee => (KColors.statutTerminee, KColors.statutTermineeBg),
      StatutDemande.annulee  => (KColors.statutAnnulee,  KColors.statutAnnuleeBg),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        statut.label,
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}
