import 'package:flutter/material.dart';
import '../../../services/domain/entities/service_offert.dart';

class ServiceItemTile extends StatelessWidget {
  final ServiceOffert service;

  const ServiceItemTile({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: theme.colorScheme.secondaryContainer,
        child: Icon(Icons.handyman_outlined,
            color: theme.colorScheme.onSecondaryContainer, size: 18),
      ),
      title: Text(service.titre,
          style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(service.categorie.label),
      trailing: service.tarif != null
          ? Text(service.tarifLabel,
              style: TextStyle(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold))
          : const Text('Prix libre',
              style: TextStyle(color: Colors.grey, fontSize: 12)),
    );
  }
}
