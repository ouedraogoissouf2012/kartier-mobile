import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/couleurs_statut.dart';
import '../../domain/entities/echec_enregistrement.dart';
import '../libelles_vocal.dart';
import '../viewmodels/enregistrement_vocal_cubit.dart';
import '../viewmodels/lecture_vocale_cubit.dart';
import 'lecteur_vocal.dart';
import 'onde_sonore.dart';

/// Bas de la conversation : la saisie d'un message texte et, à la place du bouton d'envoi tant que le
/// champ est vide, le micro. Pendant un message vocal, la zone montre l'enregistrement en cours, puis
/// son aperçu et son envoi.
class ZoneSaisieChat extends StatelessWidget {
  const ZoneSaisieChat({
    super.key,
    required this.controleur,
    required this.envoiTexteEnCours,
    required this.onEnvoyerTexte,
    required this.onEnvoyerVocal,
  });

  final TextEditingController controleur;

  /// Un message texte est en route.
  final bool envoiTexteEnCours;
  final VoidCallback onEnvoyerTexte;
  final VoidCallback onEnvoyerVocal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          boxShadow: [BoxShadow(blurRadius: 4, color: Colors.black.withValues(alpha: 0.08))],
        ),
        child: BlocBuilder<EnregistrementVocalCubit, EtatEnregistrementVocal>(
          builder: (context, etat) => switch (etat) {
            EnregistrementInactif(:final echec) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (echec != null) _ExplicationEchec(echec: echec),
                  _BarreTexte(
                    controleur: controleur,
                    envoiEnCours: envoiTexteEnCours,
                    onEnvoyer: onEnvoyerTexte,
                    microDisponible: true,
                  ),
                ],
              ),
            DemandeMicro() => _BarreTexte(
                controleur: controleur,
                envoiEnCours: envoiTexteEnCours,
                onEnvoyer: onEnvoyerTexte,
                microDisponible: false,
              ),
            EnregistrementEnCours(:final ecoule, :final niveaux) => _PanneauEnregistrement(ecoule: ecoule, niveaux: niveaux),
            EnregistrementPret(:final enregistrement, :final dureeMaxAtteinte, :final echec) => _PanneauApercu(
                source: SourceFichier(enregistrement.chemin, enregistrement.duree),
                dureeMaxAtteinte: dureeMaxAtteinte,
                echec: echec,
                onEnvoyer: onEnvoyerVocal,
              ),
            EnvoiVocalEnCours(:final enregistrement, :final part) => _PanneauApercu(
                source: SourceFichier(enregistrement.chemin, enregistrement.duree),
                envoi: (part: part),
                onEnvoyer: onEnvoyerVocal,
              ),
          },
        ),
      ),
    );
  }
}

class _BarreTexte extends StatelessWidget {
  const _BarreTexte({
    required this.controleur,
    required this.envoiEnCours,
    required this.onEnvoyer,
    required this.microDisponible,
  });

  final TextEditingController controleur;
  final bool envoiEnCours;
  final VoidCallback onEnvoyer;

  /// Faux pendant la demande d'autorisation du micro (fenêtre du système ouverte).
  final bool microDisponible;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controleur,
            minLines: 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Votre message...',
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
              filled: true,
              fillColor: theme.colorScheme.surfaceContainerHighest,
            ),
            onSubmitted: (_) => onEnvoyer(),
          ),
        ),
        const SizedBox(width: 8),
        if (envoiEnCours)
          const SizedBox(width: 44, height: 44, child: CircularProgressIndicator(strokeWidth: 2))
        else
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controleur,
            builder: (context, saisie, _) => saisie.text.trim().isEmpty
                ? IconButton.filledTonal(
                    tooltip: LibellesVocal.enregistrer,
                    onPressed: microDisponible ? () => context.read<EnregistrementVocalCubit>().demarrer() : null,
                    icon: const Icon(Icons.mic_rounded),
                  )
                : IconButton.filled(
                    tooltip: LibellesVocal.envoyerTexte,
                    onPressed: onEnvoyer,
                    icon: const Icon(Icons.send_rounded),
                  ),
          ),
      ],
    );
  }
}

/// Pourquoi le micro n'a rien donné, au-dessus de la saisie. Zone « live » : lue dès qu'elle paraît.
class _ExplicationEchec extends StatelessWidget {
  const _ExplicationEchec({required this.echec});

  final EchecEnregistrement echec;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = CouleursStatut.de(theme);
    final cubit = context.read<EnregistrementVocalCubit>();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: DecoratedBox(
        decoration: BoxDecoration(color: couleurs.fondAttention, borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 12, top: 4, bottom: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Semantics(
                        container: true,
                        liveRegion: true,
                        child: Text(
                          LibellesVocal.echecEnregistrement(echec),
                          style: theme.textTheme.bodyMedium?.copyWith(color: couleurs.contenuAttention),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: LibellesVocal.fermer,
                    color: couleurs.contenuAttention,
                    onPressed: cubit.oublierEchec,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              if (echec is AccesMicroRefuse)
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: couleurs.contenuAttention),
                  onPressed: () => _ouvrirReglages(context, cubit),
                  icon: const Icon(Icons.settings_outlined),
                  label: const Text(LibellesVocal.ouvrirReglages),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> _ouvrirReglages(BuildContext context, EnregistrementVocalCubit cubit) async {
    final messager = ScaffoldMessenger.of(context);
    if (!await cubit.ouvrirReglages()) {
      messager.showSnackBar(const SnackBar(content: Text(LibellesVocal.reglagesIndisponibles)));
    }
  }
}

class _PanneauEnregistrement extends StatelessWidget {
  const _PanneauEnregistrement({required this.ecoule, required this.niveaux});

  final Duration ecoule;
  final List<double> niveaux;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cubit = context.read<EnregistrementVocalCubit>();
    final couleurs = CouleursStatut.de(theme);
    return Row(
      children: [
        IconButton(
          tooltip: LibellesVocal.annulerEnregistrement,
          onPressed: cubit.annuler,
          icon: const Icon(Icons.delete_outline_rounded),
        ),
        ExcludeSemantics(child: Icon(Icons.fiber_manual_record_rounded, size: 14, color: couleurs.contenuDanger)),
        const SizedBox(width: 6),
        // Le chronomètre passe à la ligne plutôt que de déborder quand le texte est agrandi.
        Flexible(
          flex: 2,
          child: Text(
            LibellesVocal.chronometre(ecoule),
            semanticsLabel: LibellesVocal.chronometreLu(ecoule),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(flex: 3, child: OndeSonore(niveaux: niveaux, couleur: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(width: 8),
        IconButton.filled(
          tooltip: LibellesVocal.arreterEnregistrement,
          onPressed: cubit.arreter,
          icon: const Icon(Icons.stop_rounded),
        ),
      ],
    );
  }
}

class _PanneauApercu extends StatelessWidget {
  const _PanneauApercu({
    required this.source,
    required this.onEnvoyer,
    this.dureeMaxAtteinte = false,
    this.echec,
    this.envoi,
  });

  final SourceFichier source;
  final VoidCallback onEnvoyer;
  final bool dureeMaxAtteinte;
  final EchecEnvoiVocal? echec;

  /// Envoi en cours, avec la part déjà partie si elle est connue.
  final ({double? part})? envoi;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cubit = context.read<EnregistrementVocalCubit>();
    final envoi = this.envoi;
    final echec = this.echec;
    final styleNote = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final annonce = switch ((envoi, echec)) {
      ((:final part), _) => LibellesVocal.envoiEnCours(part),
      (null, final echec?) => LibellesVocal.echecEnvoi(echec),
      (null, null) when dureeMaxAtteinte => LibellesVocal.dureeMaxAtteinte,
      _ => null,
    };
    final peutEnvoyer = envoi == null && (echec == null || echec.cause.peutReessayer);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Emplacement fixe : une annonce qui paraît ne déplace pas le lecteur.
        Semantics(
          container: true,
          liveRegion: true,
          child: annonce == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsetsDirectional.only(start: 12, top: 4, end: 12),
                  child: Text(
                    annonce,
                    style: echec != null && envoi == null
                        ? theme.textTheme.bodySmall?.copyWith(color: CouleursStatut.de(theme).contenuDanger)
                        : styleNote,
                  ),
                ),
        ),
        if (envoi != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: LinearProgressIndicator(value: envoi.part),
          ),
        Row(
          children: [
            IconButton(
              tooltip: LibellesVocal.supprimerEnregistrement,
              onPressed: envoi == null ? cubit.annuler : null,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
            Expanded(
              child: LecteurVocal(
                source: source,
                couleur: theme.colorScheme.onPrimaryContainer,
                couleurTexte: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 4),
            if (peutEnvoyer)
              IconButton.filled(
                tooltip: echec == null ? LibellesVocal.envoyer : LibellesVocal.reessayerEnvoi,
                onPressed: onEnvoyer,
                icon: Icon(echec == null ? Icons.send_rounded : Icons.refresh_rounded),
              )
            else if (envoi != null)
              const SizedBox.square(
                dimension: 48,
                child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2)),
              ),
          ],
        ),
      ],
    );
  }
}
