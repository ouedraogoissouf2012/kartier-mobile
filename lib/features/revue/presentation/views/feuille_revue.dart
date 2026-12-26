import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../injection/injection.dart';
import '../../domain/entities/revue_demande.dart';
import '../../domain/entities/saisie_revue.dart';
import '../../domain/repositories/revue_repository.dart';
import '../demande_evaluee.dart';
import '../libelles_revue.dart';
import '../viewmodels/revue_cubit.dart';
import '../widgets/bandeau_revue.dart';
import '../widgets/contenu_revue.dart';
import '../widgets/etat_echec_revue.dart';

/// Ouvre la feuille d'évaluation de [demande] : la revue est lue sur le serveur à l'ouverture.
/// [horloge] donne la date de l'appareil (l'année n'est écrite que si elle diffère).
Future<void> ouvrirFeuilleRevue(
  BuildContext context,
  DemandeEvaluee demande, {
  DateTime Function() horloge = DateTime.now,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => BlocProvider(
        create: (_) => RevueCubit(getIt<RevueRepository>(), demandeId: demande.id),
        child: FeuilleRevue(demande: demande, horloge: horloge),
      ),
    );

/// Évaluation en double aveugle d'une demande terminée, côté client comme côté prestataire.
///
/// Attend un [RevueCubit] fourni par l'appelant ([ouvrirFeuilleRevue]). Le contenu défile : il
/// reste lisible en texte agrandi et au-dessus du clavier.
class FeuilleRevue extends StatefulWidget {
  const FeuilleRevue({super.key, required this.demande, this.horloge = DateTime.now});

  final DemandeEvaluee demande;
  final DateTime Function() horloge;

  @override
  State<FeuilleRevue> createState() => _FeuilleRevueState();
}

class _FeuilleRevueState extends State<FeuilleRevue> {
  final _cleAnnonce = GlobalKey();
  AnnonceRevue? _annonce;

  @override
  void initState() {
    super.initState();
    context.read<RevueCubit>().charger();
  }

  Future<void> _noter(SaisieRevue saisie) async {
    final cubit = context.read<RevueCubit>();
    // Retirée puis remise : une annonce identique à la précédente est lue à nouveau.
    setState(() => _annonce = null);
    final annonce = LibellesRevue.annonce(await cubit.noter(saisie));
    if (!mounted || annonce == null) return;
    setState(() => _annonce = annonce);
    // L'annonce suit le contenu : la faire voir même si la feuille a défilé (formulaire long,
    // texte agrandi).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final cible = _cleAnnonce.currentContext;
      if (cible == null || !cible.mounted) return;
      Scrollable.ensureVisible(cible, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
    });
  }

  @override
  Widget build(BuildContext context) {
    final annonce = _annonce;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: BlocBuilder<RevueCubit, RevueState>(
          builder: (context, etat) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _EnteteFeuille(demande: widget.demande, role: etat is RevueChargee ? etat.revue.role : null),
              const SizedBox(height: 20),
              switch (etat) {
                RevueChargee(:final revue, :final envoiEnCours) => ContenuRevue(
                    revue: revue,
                    envoiEnCours: envoiEnCours,
                    maintenant: widget.horloge(),
                    onNoter: _noter,
                  ),
                RevueEchec(:final cause) => EtatEchecRevue(
                    cause: cause,
                    onReessayer: context.read<RevueCubit>().charger,
                  ),
                RevueInitiale() || RevueChargement() => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator(semanticsLabel: 'Chargement de l’évaluation')),
                  ),
              },
              // Emplacement fixe : l'annonce ne décale pas le formulaire, qui garde sa saisie.
              if (annonce == null)
                const SizedBox.shrink()
              else
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: BandeauRevue(key: _cleAnnonce, annonce: annonce),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EnteteFeuille extends StatelessWidget {
  const _EnteteFeuille({required this.demande, required this.role});

  final DemandeEvaluee demande;

  /// Rôle du lecteur, connu une fois la revue chargée.
  final RoleRevue? role;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final role = this.role;
    final nomAutre = role == null ? null : demande.nomAutrePartie(role);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Évaluation', style: theme.textTheme.headlineMedium?.copyWith(color: couleurs.onSurface)),
        ),
        const SizedBox(height: 4),
        Text(demande.titre, style: theme.textTheme.titleMedium?.copyWith(color: couleurs.onSurface)),
        if (nomAutre != null) ...[
          const SizedBox(height: 2),
          Text('Prestation avec $nomAutre', style: theme.textTheme.bodyMedium?.copyWith(color: couleurs.onSurface)),
        ],
      ],
    );
  }
}
