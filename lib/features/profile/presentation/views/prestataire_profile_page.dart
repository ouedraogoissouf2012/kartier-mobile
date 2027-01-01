import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/error/cause_echec_chargement.dart';
import '../../../../core/hors_ligne/bandeau_hors_ligne.dart';
import '../../../../core/hors_ligne/lecture.dart';
import '../../../trust_score/presentation/viewmodels/trust_score_cubit.dart';
import '../../../trust_score/presentation/widgets/section_trust_score.dart';
import '../../../chat/presentation/viewmodels/ouverture_conversation_cubit.dart';
import '../../domain/entities/prestataire_profile.dart';
import '../viewmodels/profile_cubit.dart';
import '../widgets/barre_actions_profil.dart';
import '../widgets/entete_profil.dart';
import '../widgets/etat_echec_profil.dart';
import '../widgets/evaluation_card.dart';
import '../widgets/service_item_tile.dart';
import '../widgets/statistiques_prestataire.dart';

/// Profil d'un prestataire : en-tête, Trust Score, services et avis révélés ; actions
/// « Contacter » et « Faire une demande » sur un profil public ; statistiques, modification
/// et demandes reçues sur mon propre profil.
///
/// Attend un [ProfileCubit] et un [TrustScoreCubit] fournis par l'appelant (routeur, onglet de
/// l'accueil), et, sur un profil public, un [OuvertureConversationCubit] (« Contacter », #21). Le
/// Trust Score est lu à part : son échec n'empêche pas d'afficher le profil.
class PrestataireProfilePage extends StatefulWidget {
  final String prestataireId;

  /// Mon propre profil, affiché dans un onglet de l'accueil (qui a déjà sa barre de titre).
  final bool isOwnProfile;

  /// Contenu réservé à mon propre profil, sous le Trust Score (vérification d'identité, #12) :
  /// fourni par l'accueil, pour que le profil ne dépende pas des fonctions de compte. Ignoré sur un
  /// profil public.
  final Widget? sectionCompte;

  const PrestataireProfilePage({
    super.key,
    required this.prestataireId,
    this.isOwnProfile = false,
    this.sectionCompte,
  });

  @override
  State<PrestataireProfilePage> createState() => _PrestataireProfilePageState();
}

class _PrestataireProfilePageState extends State<PrestataireProfilePage> {
  @override
  void initState() {
    super.initState();
    _chargerProfil();
    context.read<TrustScoreCubit>().charger(widget.prestataireId);
  }

  void _chargerProfil() {
    final profil = context.read<ProfileCubit>();
    widget.isOwnProfile ? profil.loadMyProfile() : profil.loadProfile(widget.prestataireId);
  }

  /// Relit le profil, et le Trust Score s'il avait échoué lui aussi (sinon il est conservé).
  void _reessayer() {
    _chargerProfil();
    final trustScore = context.read<TrustScoreCubit>();
    if (trustScore.state is TrustScoreError) trustScore.recharger();
  }

  /// « Contacter » (#21) : la conversation s'ouvre par-dessus le profil ; un échec est annoncé ici,
  /// et le bouton redevient disponible.
  Future<void> _contacter() async {
    final resultat = await context.read<OuvertureConversationCubit>().contacter(widget.prestataireId);
    if (!mounted) return;
    if (resultat case OuvertureEchouee(:final message)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void _demander(PrestataireProfile profil) => context.push('/demandes/creer', extra: {
        'prestataireId': widget.prestataireId,
        'prestataireNom': profil.nom,
      });

  @override
  Widget build(BuildContext context) {
    final monProfil = widget.isOwnProfile;

    return Scaffold(
      appBar: monProfil ? null : AppBar(title: const Text('Profil prestataire')),
      body: BlocBuilder<ProfileCubit, ProfileState>(
        builder: (context, etat) => switch (etat) {
          ProfileLoaded(:final profile, :final stats, :final provenance) => _ProfilCharge(
              profil: profile,
              stats: stats,
              provenance: provenance,
              onActualiser: _chargerProfil,
              monProfil: monProfil,
              sectionCompte: monProfil ? widget.sectionCompte : null,
            ),
          ProfileLoadError(:final cause) => EtatEchecProfil(cause: cause, onReessayer: _reessayer),
          ProfileError() =>
            EtatEchecProfil(cause: CauseEchecChargement.inconnue, onReessayer: _reessayer),
          _ => const Center(
              child: CircularProgressIndicator(semanticsLabel: 'Chargement du profil'),
            ),
        },
      ),
      bottomNavigationBar: monProfil
          ? null
          : BlocBuilder<ProfileCubit, ProfileState>(
              builder: (context, etat) => etat is ProfileLoaded
                  ? BlocBuilder<OuvertureConversationCubit, OuvertureConversationState>(
                      builder: (context, ouverture) => BarreActionsProfil(
                        onContacter: _contacter,
                        onDemander: () => _demander(etat.profile),
                        contactEnCours: ouverture is OuvertureEnCours,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
      floatingActionButton: monProfil
          ? FloatingActionButton.extended(
              heroTag: 'fab_recues',
              onPressed: () => context.push('/demandes/recues'),
              icon: const Icon(Icons.inbox_outlined),
              label: const Text('Demandes reçues'),
            )
          : null,
    );
  }
}

class _ProfilCharge extends StatelessWidget {
  const _ProfilCharge({
    required this.profil,
    required this.stats,
    required this.provenance,
    required this.onActualiser,
    required this.monProfil,
    this.sectionCompte,
  });

  final PrestataireProfile profil;
  final PrestataireStats? stats;
  final Provenance provenance;
  final VoidCallback onActualiser;
  final bool monProfil;
  final Widget? sectionCompte;

  static const _marges = EdgeInsets.symmetric(horizontal: 16);

  @override
  Widget build(BuildContext context) {
    final statistiques = stats;
    final compte = sectionCompte;

    final copie = provenance;
    return CustomScrollView(
      slivers: [
        // Hors ligne (#15) : mon profil vient de sa copie locale ; l'indicateur dit de quand.
        if (copie is DuCache)
          SliverToBoxAdapter(child: BandeauHorsLigne(copie: copie, onActualiser: onActualiser)),
        SliverToBoxAdapter(
          child: EnteteProfil(
            profil: profil,
            onModifier: monProfil ? () => context.push('/profile/edit') : null,
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          sliver: SliverList.list(
            children: [
              const SectionTrustScore(),
              if (compte != null) ...[
                const SizedBox(height: 16),
                compte,
              ],
              if (statistiques != null) ...[
                const SizedBox(height: 16),
                StatistiquesPrestataire(stats: statistiques),
              ],
            ],
          ),
        ),
        const _TitreSection(titre: 'Services proposés'),
        if (profil.services.isEmpty)
          const _SectionVide(texte: 'Aucun service proposé pour l’instant.')
        else
          SliverPadding(
            padding: _marges,
            sliver: SliverList.separated(
              itemCount: profil.services.length,
              itemBuilder: (_, i) => ServiceItemTile(service: profil.services[i]),
              separatorBuilder: (_, __) => const SizedBox(height: 12),
            ),
          ),
        // Réalisations (portfolio, photos avant / après) : emplacement réservé ici, entre les
        // services et les avis. Le backend n'expose aucune photo de réalisation : rien n'est
        // affiché tant qu'aucune source n'existe (#7, issue backend à créer).
        const _TitreSection(
          titre: 'Avis clients',
          precision: 'Un avis n’est publié qu’une fois que le client et le prestataire se sont '
              'notés, ou à la fin du délai de notation.',
        ),
        if (profil.evaluations.isEmpty)
          const _SectionVide(texte: 'Aucun avis publié pour l’instant.')
        else
          SliverPadding(
            padding: _marges,
            sliver: SliverList.separated(
              itemCount: profil.evaluations.length,
              itemBuilder: (_, i) => EvaluationCard(eval: profil.evaluations[i]),
              separatorBuilder: (_, __) => const SizedBox(height: 12),
            ),
          ),
        // Place laissée au bouton flottant « Demandes reçues » sur mon profil.
        SliverToBoxAdapter(child: SizedBox(height: monProfil ? 96 : 24)),
      ],
    );
  }
}

class _TitreSection extends StatelessWidget {
  const _TitreSection({required this.titre, this.precision});

  final String titre;
  final String? precision;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final texte = precision;

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 12),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(header: true, child: Text(titre, style: theme.textTheme.titleLarge)),
            if (texte != null) ...[
              const SizedBox(height: 4),
              Text(
                texte,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionVide extends StatelessWidget {
  const _SectionVide({required this.texte});

  final String texte;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverToBoxAdapter(
        child: Text(
          texte,
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface),
        ),
      ),
    );
  }
}
