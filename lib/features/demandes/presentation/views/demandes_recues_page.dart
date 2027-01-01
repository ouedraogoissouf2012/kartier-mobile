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

class DemandesRecuesPage extends StatefulWidget {
  const DemandesRecuesPage({super.key});

  @override
  State<DemandesRecuesPage> createState() => _DemandesRecuesPageState();
}

class _DemandesRecuesPageState extends State<DemandesRecuesPage> {
  late Future<Lecture<List<Demande>>> _future;

  @override
  void initState() {
    super.initState();
    _future = getIt<DemandeRepository>().getDemandesRecues();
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
          const SnackBar(content: Text('Erreur lors de la mise à jour'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _recharger() {
    setState(() {
      _future = getIt<DemandeRepository>().getDemandesRecues();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Demandes reçues')),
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
            Icon(Icons.inbox_outlined, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('Aucune demande reçue', style: TextStyle(color: Colors.grey)),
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
            _DemandeRecueCard(demande: demandes[i], onUpdateStatut: _updateStatut),
      ),
    );
  }
}

class _DemandeRecueCard extends StatelessWidget {
  final Demande demande;
  final void Function(Demande, StatutDemande) onUpdateStatut;

  const _DemandeRecueCard({required this.demande, required this.onUpdateStatut});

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
            if (demande.clientNom != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 16, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text('Client : ${demande.clientNom!}',
                      style: const TextStyle(color: Colors.grey, fontSize: 13)),
                ],
              ),
            ],
            if (demande.adresse != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.place_outlined, size: 16, color: Colors.grey),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(demande.adresse!,
                        style: const TextStyle(color: Colors.grey, fontSize: 13)),
                  ),
                ],
              ),
            ],
            if (demande.description != null) ...[
              const SizedBox(height: 8),
              Text(demande.description!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13)),
            ],
            if (statut == StatutDemande.ouverte) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: () => onUpdateStatut(demande, StatutDemande.annulee),
                    icon: const Icon(Icons.close, size: 18),
                    label: const Text('Refuser'),
                    style: TextButton.styleFrom(foregroundColor: Colors.red),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () => onUpdateStatut(demande, StatutDemande.enCours),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Accepter'),
                  ),
                ],
              ),
            ],
            if (statut == StatutDemande.enCours) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: () => onUpdateStatut(demande, StatutDemande.terminee),
                  icon: const Icon(Icons.done_all, size: 18),
                  label: const Text('Marquer terminée'),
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
