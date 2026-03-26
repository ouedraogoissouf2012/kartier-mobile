import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../domain/entities/prestataire_profile.dart';
import '../viewmodels/profile_cubit.dart';
import '../widgets/rating_bar.dart';
import '../widgets/service_item_tile.dart';
import '../widgets/evaluation_card.dart';

class PrestataireProfilePage extends StatefulWidget {
  final String prestataireId;
  final bool isOwnProfile;

  const PrestataireProfilePage({
    super.key,
    required this.prestataireId,
    this.isOwnProfile = false,
  });

  @override
  State<PrestataireProfilePage> createState() => _PrestataireProfilePageState();
}

class _PrestataireProfilePageState extends State<PrestataireProfilePage> {
  @override
  void initState() {
    super.initState();
    widget.isOwnProfile
        ? context.read<ProfileCubit>().loadMyProfile()
        : context.read<ProfileCubit>().loadProfile(widget.prestataireId);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: BlocBuilder<ProfileCubit, ProfileState>(
        builder: (context, state) {
          if (state is ProfileLoading || state is ProfileInitial) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is ProfileError) {
            return Center(child: Text(state.message));
          }

          if (state is ProfileLoaded) {
            final p = state.profile;

            return CustomScrollView(
              slivers: [
                // En-tête avec photo et nom
                SliverAppBar(
                  expandedHeight: 220,
                  pinned: true,
                  flexibleSpace: FlexibleSpaceBar(
                    background: _ProfileHeader(
                      nom: p.nom,
                      photoUrl: p.photoUrl,
                      quartierNom: p.quartierNom,
                    ),
                  ),
                  actions: widget.isOwnProfile
                      ? [
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () => context.push('/profile/edit'),
                          )
                        ]
                      : [
                          IconButton(
                            icon: const Icon(Icons.star_outline),
                            tooltip: 'Évaluer',
                            onPressed: () => _showEvaluationDialog(context, p.id),
                          ),
                        ],
                ),

                // Note moyenne
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        RatingBar(note: p.noteMoyenne ?? 0),
                        const SizedBox(width: 8),
                        Text(p.noteMoyenneLabel,
                            style: theme.textTheme.bodyMedium),
                      ],
                    ),
                  ),
                ),

                // Stats (uniquement sur le profil personnel)
                if (widget.isOwnProfile && state.stats != null)
                  SliverToBoxAdapter(
                    child: _StatsSection(stats: state.stats!),
                  ),

                // Services proposés
                if (p.services.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text('Services proposés',
                          style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => ServiceItemTile(service: p.services[i]),
                      childCount: p.services.length,
                    ),
                  ),
                ],

                // Évaluations
                if (p.evaluations.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Text('Avis clients',
                          style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => EvaluationCard(eval: p.evaluations[i]),
                      childCount: p.evaluations.length,
                    ),
                  ),
                ],

                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            );
          }

          return const SizedBox.shrink();
        },
      ),
      // Boutons d'action
      floatingActionButton: widget.isOwnProfile
          ? FloatingActionButton.extended(
              heroTag: 'fab_recues',
              onPressed: () => context.push('/demandes/recues'),
              icon: const Icon(Icons.inbox_outlined),
              label: const Text('Demandes reçues'),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FloatingActionButton.small(
                  heroTag: 'fab_chat',
                  onPressed: () => context.push(
                    '/chat/new',
                    extra: widget.prestataireId,
                  ),
                  tooltip: 'Contacter',
                  child: const Icon(Icons.chat_bubble_outline),
                ),
                const SizedBox(height: 8),
                FloatingActionButton.extended(
                  heroTag: 'fab_demande',
                  onPressed: () {
                    final state = context.read<ProfileCubit>().state;
                    final nom = state is ProfileLoaded ? state.profile.nom : null;
                    context.push('/demandes/creer', extra: {
                      'prestataireId':  widget.prestataireId,
                      'prestataireNom': nom,
                    });
                  },
                  icon: const Icon(Icons.send_outlined),
                  label: const Text('Faire une demande'),
                ),
              ],
            ),
    );
  }

  void _showEvaluationDialog(BuildContext ctx, String evalueId) {
    int selectedNote = 5;
    final commentaireCtrl = TextEditingController();

    showDialog(
      context: ctx,
      builder: (_) => StatefulBuilder(
        builder: (context, setStateDlg) => AlertDialog(
          title: const Text('Évaluer ce prestataire'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RatingBar(
                note: selectedNote.toDouble(),
                interactive: true,
                onChanged: (n) => setStateDlg(() => selectedNote = n),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: commentaireCtrl,
                decoration: const InputDecoration(
                  labelText: 'Commentaire (optionnel)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(context);
                ctx.read<ProfileCubit>().submitEvaluation(
                  evalueId: evalueId,
                  note: selectedNote,
                  commentaire: commentaireCtrl.text.trim().isEmpty
                      ? null
                      : commentaireCtrl.text.trim(),
                );
              },
              child: const Text('Envoyer'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsSection extends StatelessWidget {
  final PrestataireStats stats;
  const _StatsSection({required this.stats});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Mes statistiques',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _StatCard(label: 'Demandes', value: '${stats.totalDemandes}', icon: Icons.inbox_outlined)),
              const SizedBox(width: 8),
              Expanded(child: _StatCard(label: 'Acceptées', value: '${stats.demandesAcceptees}', icon: Icons.check_circle_outline, color: Colors.green)),
              const SizedBox(width: 8),
              Expanded(child: _StatCard(label: 'Terminées', value: '${stats.demandesTerminees}', icon: Icons.task_alt, color: Colors.blue)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _StatCard(label: 'Refusées', value: '${stats.demandesRefusees}', icon: Icons.cancel_outlined, color: Colors.red)),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: _StatCard(
                  label: "Taux d'acceptation",
                  value: '${stats.tauxAcceptation}%',
                  icon: Icons.percent,
                  color: stats.tauxAcceptation >= 70 ? Colors.green : Colors.orange,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? color;

  const _StatCard({required this.label, required this.value, required this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: c),
          const SizedBox(height: 4),
          Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: c)),
          Text(label, style: theme.textTheme.labelSmall?.copyWith(color: Colors.grey.shade600)),
        ],
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final String nom;
  final String? photoUrl;
  final String? quartierNom;

  const _ProfileHeader({required this.nom, this.photoUrl, this.quartierNom});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            theme.colorScheme.primary,
            theme.colorScheme.primary.withValues(alpha: 0.7),
          ],
        ),
      ),
      child: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 40),
            CircleAvatar(
              radius: 44,
              backgroundImage: photoUrl != null ? NetworkImage(photoUrl!) : null,
              backgroundColor: theme.colorScheme.primaryContainer,
              child: photoUrl == null
                  ? Text(nom[0].toUpperCase(),
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold))
                  : null,
            ),
            const SizedBox(height: 12),
            Text(nom,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
            if (quartierNom != null) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.place_outlined, color: Colors.white70, size: 16),
                  const SizedBox(width: 4),
                  Text(quartierNom!,
                      style: const TextStyle(color: Colors.white70, fontSize: 13)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
