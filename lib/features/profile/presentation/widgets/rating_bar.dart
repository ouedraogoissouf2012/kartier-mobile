import 'package:flutter/material.dart';

class RatingBar extends StatelessWidget {
  final double note;
  final bool interactive;
  final void Function(int)? onChanged;

  const RatingBar({
    super.key,
    required this.note,
    this.interactive = false,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final color = Colors.amber.shade600;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final filled = i < note.floor();
        final half = !filled && i < note;

        if (interactive) {
          return GestureDetector(
            onTap: () => onChanged?.call(i + 1),
            child: Icon(Icons.star_rounded,
                color: i < note ? color : Colors.grey.shade300, size: 32),
          );
        }

        return Icon(
          half ? Icons.star_half_rounded : Icons.star_rounded,
          color: filled || half ? color : Colors.grey.shade300,
          size: 20,
        );
      }),
    );
  }
}
