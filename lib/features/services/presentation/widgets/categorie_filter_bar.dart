import 'package:flutter/material.dart';
import '../../domain/entities/service_offert.dart';

class CategorieFilterBar extends StatelessWidget {
  final CategorieService? selected;
  final ValueChanged<CategorieService?> onSelected;

  const CategorieFilterBar({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          // Chip "Tous"
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: const Text('Tous'),
              selected: selected == null,
              onSelected: (_) => onSelected(null),
              selectedColor: theme.colorScheme.primaryContainer,
            ),
          ),
          // Chips par catégorie
          ...CategorieService.values.map((cat) => Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(cat.label),
              selected: selected == cat,
              onSelected: (_) => onSelected(selected == cat ? null : cat),
              selectedColor: theme.colorScheme.primaryContainer,
            ),
          )),
        ],
      ),
    );
  }
}
