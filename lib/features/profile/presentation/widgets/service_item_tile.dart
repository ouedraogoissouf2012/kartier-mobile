import 'package:flutter/material.dart';
import '../../../services/domain/entities/service_offert.dart';

/// Un service proposé par le prestataire : titre, catégorie, tarif (ou prix à discuter) et,
/// s'il y a lieu, son indisponibilité. Mise en colonne : rien ne déborde en texte agrandi.
class ServiceItemTile extends StatelessWidget {
  final ServiceOffert service;

  const ServiceItemTile({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final textes = theme.textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: CircleAvatar(
                radius: 20,
                backgroundColor: couleurs.secondaryContainer,
                child: Icon(Icons.handyman_outlined, color: couleurs.onSecondaryContainer, size: 20),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(service.titre, style: textes.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    service.categorie.label,
                    style: textes.bodySmall?.copyWith(color: couleurs.onSurface),
                  ),
                  const SizedBox(height: 8),
                  Text(service.tarifLabel, style: textes.titleSmall),
                  if (!service.disponible) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Indisponible pour le moment',
                      style: textes.bodySmall?.copyWith(
                        color: couleurs.onSurface,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
