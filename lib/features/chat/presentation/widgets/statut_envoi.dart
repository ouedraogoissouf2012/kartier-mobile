import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/envoi_message.dart';
import '../../domain/entities/message_en_attente.dart';
import '../libelles_envoi.dart';
import '../viewmodels/chat_cubit.dart';

/// État d'envoi d'un message pas encore confirmé par le serveur, à la place de son heure dans la
/// bulle (#15). Un envoi non confirmé ou refusé ouvre, au toucher, le choix de le renvoyer ou de le
/// supprimer.
class StatutEnvoi extends StatelessWidget {
  const StatutEnvoi({super.key, required this.message, required this.couleur});

  final MessageEnAttente message;

  /// Couleur du texte de la bulle.
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    final etat = message.envoi.etat;
    final icone = switch (etat) {
      EtatEnvoi.aEnvoyer when message.attendLeReseau => Icons.cloud_off_rounded,
      EtatEnvoi.aEnvoyer || EtatEnvoi.enCours => Icons.schedule_rounded,
      EtatEnvoi.nonConfirme => Icons.help_outline_rounded,
      EtatEnvoi.refuse => Icons.error_outline_rounded,
    };
    final texte = LibellesEnvoi.statut(message);
    final ligne = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(child: Icon(icone, size: 14, color: couleur)),
        const SizedBox(width: 4),
        // Souple : en grand texte, l'état passe à la ligne au lieu de déborder de la bulle.
        Flexible(child: Text(texte, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: couleur))),
      ],
    );
    if (!LibellesEnvoi.demandeUneDecision(etat)) return ligne;

    return Semantics(
      container: true,
      button: true,
      hint: LibellesEnvoi.indiceDecision,
      child: InkWell(
        onTap: () => ouvrirActionsEnvoi(context, message.envoi),
        borderRadius: BorderRadius.circular(8),
        // Cible tactile d'au moins 48 dp de haut, sans agrandir la bulle à l'œil.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Align(alignment: Alignment.centerRight, widthFactor: 1, child: ligne),
        ),
      ),
    );
  }
}

/// Feuille de décision d'un envoi non confirmé (renvoyer, au risque d'un doublon, ou supprimer) ou
/// refusé (supprimer). Le [ChatCubit] est lu sur la page : la feuille vit dans une autre route.
Future<void> ouvrirActionsEnvoi(BuildContext context, EnvoiMessage envoi) {
  final cubit = context.read<ChatCubit>();
  // Comme la feuille de revue : hauteur ajustée au contenu, défilement s'il dépasse (grand texte).
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (feuille) => _ActionsEnvoi(envoi: envoi, cubit: cubit),
  );
}

class _ActionsEnvoi extends StatelessWidget {
  const _ActionsEnvoi({required this.envoi, required this.cubit});

  final EnvoiMessage envoi;
  final ChatCubit cubit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nonConfirme = envoi.etat == EtatEnvoi.nonConfirme;
    final titre = nonConfirme ? LibellesEnvoi.titreNonConfirme : LibellesEnvoi.titreRefuse;
    final explication =
        nonConfirme ? LibellesEnvoi.explicationNonConfirme : (envoi.motifRefus ?? LibellesEnvoi.motifRefusInconnu);

    void agir(Future<void> Function() action) {
      Navigator.of(context).pop();
      action();
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(header: true, child: Text(titre, style: theme.textTheme.titleLarge)),
            const SizedBox(height: 8),
            Text(envoi.contenu, maxLines: 3, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 12),
            Text(explication, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface)),
            const SizedBox(height: 24),
            if (envoi.peutEtreRenvoye) ...[
              FilledButton(
                onPressed: () => agir(() => cubit.renvoyer(envoi.idLocal)),
                child: const Text(LibellesEnvoi.renvoyer),
              ),
              const SizedBox(height: 8),
            ],
            OutlinedButton(
              onPressed: () => agir(() => cubit.supprimerEnvoi(envoi.idLocal)),
              child: const Text(LibellesEnvoi.supprimer),
            ),
          ],
        ),
      ),
    );
  }
}
