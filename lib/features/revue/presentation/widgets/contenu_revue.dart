import 'package:flutter/material.dart';

import '../../domain/entities/revue_demande.dart';
import '../../domain/entities/saisie_revue.dart';
import '../libelles_revue.dart';
import 'bloc_note.dart';
import 'formulaire_notation.dart';

/// La revue telle que le serveur la décrit au lecteur : le formulaire tant qu'une note est
/// possible, puis l'attente de l'autre partie, et enfin les deux notes une fois révélées. Rien n'y
/// est déduit par l'application : chaque statut vient du serveur.
class ContenuRevue extends StatelessWidget {
  const ContenuRevue({
    super.key,
    required this.revue,
    required this.envoiEnCours,
    required this.maintenant,
    required this.onNoter,
  });

  final RevueDemande revue;
  final bool envoiEnCours;

  /// Date de l'appareil : l'année n'est écrite que pour une autre année que celle-ci.
  final DateTime maintenant;

  final ValueChanged<SaisieRevue> onNoter;

  @override
  Widget build(BuildContext context) {
    final autre = LibellesRevue.autrePartie(revue.role);
    final donnee = revue.noteDonnee;
    final recue = revue.noteRecue;
    String finDuDelai() => LibellesRevue.instant(revue.echeance!, maintenant: maintenant);

    final List<Widget> blocs = switch (revue.statut) {
      StatutRevue.aNoter => [
          _TitreSection(icone: Icons.star_outline_rounded, texte: 'Notez $autre'),
          _LigneInfo(icone: Icons.schedule_rounded, texte: 'À donner avant le ${finDuDelai()}.'),
          _ExplicationDoubleAveugle(autre: autre),
          FormulaireNotation(envoiEnCours: envoiEnCours, onEnvoyer: onNoter),
        ],
      StatutRevue.enAttente => [
          const _TitreSection(icone: Icons.hourglass_top_rounded, texte: 'En attente de l’autre partie'),
          _Paragraphe(
            'Votre note est enregistrée. Les deux notes seront révélées dès que $autre aura donné la sienne, '
            'ou au plus tard le ${finDuDelai()}.',
          ),
          BlocNote(titre: 'Votre note', note: donnee!),
        ],
      StatutRevue.revelee => [
          const _TitreSection(icone: Icons.visibility_outlined, texte: 'Notes révélées'),
          BlocNote(titre: 'Note de $autre', note: recue!),
          if (donnee != null)
            BlocNote(titre: 'Votre note', note: donnee)
          else
            _Paragraphe('Vous n’avez pas donné de note : le délai a pris fin le ${finDuDelai()}.'),
        ],
      StatutRevue.close => [
          const _TitreSection(icone: Icons.event_busy_outlined, texte: 'Évaluation close'),
          if (donnee != null) ...[
            _Paragraphe(
              'Le délai a pris fin le ${finDuDelai()} sans note de $autre. Votre note lui est désormais visible.',
            ),
            BlocNote(titre: 'Votre note', note: donnee),
          ] else
            _Paragraphe('Le délai a pris fin le ${finDuDelai()} sans qu’aucune note ne soit donnée.'),
        ],
      StatutRevue.nonEvaluable => [
          const _TitreSection(icone: Icons.block_rounded, texte: 'Évaluation indisponible'),
          const _Paragraphe('Seule une prestation terminée, entre un client et un prestataire, peut être évaluée.'),
        ],
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (rang, bloc) in blocs.indexed) ...[
          if (rang > 0) const SizedBox(height: 16),
          bloc,
        ],
      ],
    );
  }
}

/// Titre d'un état de la revue, annoncé comme titre aux lecteurs d'écran.
class _TitreSection extends StatelessWidget {
  const _TitreSection({required this.icone, required this.texte});

  final IconData icone;
  final String texte;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        ExcludeSemantics(child: Icon(icone, color: theme.colorScheme.onPrimaryContainer)),
        const SizedBox(width: 8),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(texte, style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.onSurface)),
          ),
        ),
      ],
    );
  }
}

class _LigneInfo extends StatelessWidget {
  const _LigneInfo({required this.icone, required this.texte});

  final IconData icone;
  final String texte;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Icon(icone, size: 20, color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(width: 8),
        Expanded(child: _Paragraphe(texte)),
      ],
    );
  }
}

class _Paragraphe extends StatelessWidget {
  const _Paragraphe(this.texte);

  final String texte;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(texte, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface));
  }
}

/// La règle du double aveugle, dite avant que le lecteur ne note.
class _ExplicationDoubleAveugle extends StatelessWidget {
  const _ExplicationDoubleAveugle({required this.autre});

  final String autre;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: couleurs.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(child: Icon(Icons.visibility_off_outlined, size: 20, color: couleurs.onSurface)),
            const SizedBox(width: 8),
            Expanded(
              child: _Paragraphe(
                'Évaluation en double aveugle : $autre ne verra votre note qu’après avoir donné la sienne, '
                'ou à l’échéance ; vous découvrirez la sienne au même moment. Une note envoyée ne peut plus '
                'être modifiée.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
