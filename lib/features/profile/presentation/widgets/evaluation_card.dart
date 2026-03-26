import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/entities/prestataire_profile.dart';
import 'rating_bar.dart';

class EvaluationCard extends StatelessWidget {
  final Evaluation eval;

  const EvaluationCard({super.key, required this.eval});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.grey.shade200),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    child: Text(
                      eval.evaluateurNom.isNotEmpty
                          ? eval.evaluateurNom[0].toUpperCase()
                          : '?',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(eval.evaluateurNom,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  Text(
                    DateFormat('dd/MM/yyyy').format(eval.createdAt),
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              RatingBar(note: eval.note.toDouble()),
              if (eval.commentaire != null && eval.commentaire!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(eval.commentaire!,
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
