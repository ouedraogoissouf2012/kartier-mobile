import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/hors_ligne/bandeau_hors_ligne.dart';
import '../../../../core/hors_ligne/lecture.dart';
import '../../../../core/theme/couleurs_statut.dart';
import '../viewmodels/chat_cubit.dart';

/// Sous-titre de la conversation (#15) : « Hors ligne · 26/12 à 14:05 » quand les messages affichés
/// viennent de la copie locale, rien sinon. Pastille aux couleurs « attention », lisible sur la
/// barre de titre quelle qu'en soit la couleur.
class IndicateurConnexionChat extends StatelessWidget {
  const IndicateurConnexionChat({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<ChatCubit, ChatState>(
        builder: (context, etat) {
          if (etat is! ChatLoaded) return const SizedBox.shrink();
          final provenance = etat.provenance;
          if (provenance is! DuCache) return const SizedBox.shrink();
          final couleurs = CouleursStatut.de(Theme.of(context));
          final local = provenance.enregistreLe.toLocal();
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(color: couleurs.fondAttention, borderRadius: BorderRadius.circular(6)),
            child: Text(
              '${LibellesHorsLigne.titre(provenance.cause)} · ${DateFormat('dd/MM').format(local)} à '
              '${DateFormat('HH:mm').format(local)}',
              semanticsLabel: LibellesHorsLigne.resume(provenance),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: couleurs.contenuAttention),
            ),
          );
        },
      );
}

/// Action « Actualiser » de la barre de titre, présente seulement en mode hors ligne (#15).
class BoutonActualiserChat extends StatelessWidget {
  const BoutonActualiserChat({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<ChatCubit, ChatState>(
        buildWhen: (avant, apres) => _horsLigne(avant) != _horsLigne(apres),
        builder: (context, etat) => _horsLigne(etat)
            ? IconButton(
                tooltip: LibellesHorsLigne.actualiser,
                icon: const Icon(Icons.refresh_rounded),
                onPressed: () => context.read<ChatCubit>().actualiser(),
              )
            : const SizedBox.shrink(),
      );

  static bool _horsLigne(ChatState etat) => etat is ChatLoaded && etat.provenance is DuCache;
}
