import 'package:flutter/material.dart';
import '../../../../core/hors_ligne/bandeau_hors_ligne.dart';
import '../../../../core/hors_ligne/lecture.dart';
import '../../domain/entities/demande.dart';
import '../../domain/repositories/demande_repository.dart';
import '../../../../injection/injection.dart';
import '../../../revue/presentation/demande_evaluee.dart';
import '../../../revue/presentation/widgets/bouton_evaluation.dart';
import '../echec_lecture_demandes.dart';
import '../widgets/statut_chip.dart';
import 'package:kartier_mobile/main.dart'; // KColors

class MesDemandesPage extends StatefulWidget {
  const MesDemandesPage({super.key});

  @override
  State<MesDemandesPage> createState() => _MesDemandesPageState();
}

class _MesDemandesPageState extends State<MesDemandesPage> {
  late Future<Lecture<List<Demande>>> _future;

  @override
  void initState() {
    super.initState();
    _future = getIt<DemandeRepository>().getMesDemandes();
  }

  Future<void> _updateStatut(Demande d, StatutDemande statut) async {
    try {
      await getIt<DemandeRepository>().updateStatut(
        demandeId: d.id,
        statut: statut,
      );
      _recharger();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Erreur lors de la mise à jour'), backgroundColor: KColors.error),
        );
      }
    }
  }

  void _recharger() {
    setState(() {
      _future = getIt<DemandeRepository>().getMesDemandes();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mes demandes')),
      body: FutureBuilder<Lecture<List<Demande>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text(messageEchecLectureDemandes(snap.error!)));
          }
          final lecture = snap.data!;
          final provenance = lecture.provenance;
          return Column(
            children: [
              // Hors ligne (#15) : la copie enregistrée, et sa date.
              if (provenance is DuCache) BandeauHorsLigne(copie: provenance, onActualiser: _recharger),
              Expanded(child: _liste(lecture.donnees)),
            ],
          );
        },
      ),
    );
  }

  Widget _liste(List<Demande> demandes) {
    if (demandes.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_outlined, size: 64, color: KColors.textHint),
            SizedBox(height: 16),
            Text('Aucune demande pour le moment',
                style: TextStyle(color: KColors.textHint)),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () async => _recharger(),
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: demandes.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, i) =>
            _DemandeCard(demande: demandes[i], onUpdateStatut: _updateStatut),
      ),
    );
  }
}

class _DemandeCard extends StatelessWidget {
  final Demande demande;
  final void Function(Demande, StatutDemande) onUpdateStatut;

  const _DemandeCard({required this.demande, required this.onUpdateStatut});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statut = demande.statut;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(demande.titre,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                ),
                StatutChip(statut: statut),
              ],
            ),
            const SizedBox(height: 4),
            Text(demande.categorie.label,
                style: TextStyle(color: theme.colorScheme.primary, fontSize: 13)),
            if (demande.prestataireNom != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 16, color: KColors.textHint),
                  const SizedBox(width: 4),
                  Text(demande.prestataireNom!,
                      style: const TextStyle(color: KColors.textSecondary, fontSize: 13)),
                ],
              ),
            ],
            if (demande.description != null) ...[
              const SizedBox(height: 8),
              Text(demande.description!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13)),
            ],
            if (statut == StatutDemande.ouverte) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => onUpdateStatut(demande, StatutDemande.annulee),
                  icon: const Icon(Icons.cancel_outlined, size: 18),
                  label: const Text('Annuler'),
                  style: TextButton.styleFrom(foregroundColor: KColors.error),
                ),
              ),
            ],
            if (statut == StatutDemande.terminee) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: BoutonEvaluation(
                  demande: DemandeEvaluee(
                    id: demande.id,
                    titre: demande.titre,
                    clientNom: demande.clientNom,
                    prestataireNom: demande.prestataireNom,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
