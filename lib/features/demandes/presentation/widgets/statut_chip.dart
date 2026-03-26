import 'package:flutter/material.dart';
import '../../domain/entities/demande.dart';

class StatutChip extends StatelessWidget {
  final StatutDemande statut;

  const StatutChip({super.key, required this.statut});

  @override
  Widget build(BuildContext context) {
    final (color, bg) = switch (statut) {
      StatutDemande.ouverte  => (Colors.blue, Colors.blue.shade50),
      StatutDemande.enCours  => (Colors.orange, Colors.orange.shade50),
      StatutDemande.terminee => (Colors.green, Colors.green.shade50),
      StatutDemande.annulee  => (Colors.grey, Colors.grey.shade100),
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
