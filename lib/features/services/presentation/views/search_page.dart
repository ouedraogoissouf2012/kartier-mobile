import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../domain/entities/service_offert.dart';
import '../pertinence/legende_classement.dart';
import '../viewmodels/search_cubit.dart';
import '../widgets/categorie_filter_bar.dart';
import '../widgets/service_card.dart';
import 'map_page.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  bool _showMap = false;

  @override
  void initState() {
    super.initState();
    context.read<SearchCubit>().locateAndSearch();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Services à proximité'),
        actions: [
          IconButton(
            icon: Icon(_showMap ? Icons.list : Icons.map_outlined),
            tooltip: _showMap ? 'Vue liste' : 'Vue carte',
            onPressed: () => setState(() => _showMap = !_showMap),
          ),
        ],
      ),
      body: Column(
        children: [
          // Barre de filtres par catégorie
          BlocBuilder<SearchCubit, SearchState>(
            builder: (context, state) {
              final selected = state is SearchSuccess ? state.categorieFiltre : null;
              return CategorieFilterBar(
                selected: selected,
                onSelected: (cat) =>
                    context.read<SearchCubit>().filterByCategorie(cat),
              );
            },
          ),
          // Contenu principal
          Expanded(
            child: BlocBuilder<SearchCubit, SearchState>(
              builder: (context, state) {
                if (state is SearchLocating || state is SearchLoading) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (state is SearchError) {
                  return _ErrorView(
                    message: state.message,
                    onRetry: () => context.read<SearchCubit>().locateAndSearch(),
                  );
                }

                if (state is SearchSuccess) {
                  if (state.services.isEmpty) {
                    return const _EmptyView();
                  }

                  if (_showMap) {
                    return MapPage(
                      services: state.services,
                      userLatitude: state.position.latitude,
                      userLongitude: state.position.longitude,
                    );
                  }

                  return _ListView(services: state.services);
                }

                return const SizedBox.shrink();
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.read<SearchCubit>().locateAndSearch(),
        icon: const Icon(Icons.my_location),
        label: const Text('Ma position'),
      ),
    );
  }
}

/// Les résultats dans l'ordre exact du serveur, du plus pertinent au moins pertinent (#17) :
/// chaque carte reçoit son rang, qui décide du badge « Meilleure correspondance ».
class _ListView extends StatelessWidget {
  final List<ServiceOffert> services;
  const _ListView({required this.services});

  @override
  Widget build(BuildContext context) {
    // La légende n'apparaît que si le serveur a classé par pertinence (au moins un résultat en
    // porte une) : un serveur d'avant #13 classait par distance.
    final enTete = services.any((s) => s.pertinence != null) ? 1 : 0;
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: enTete + services.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        if (i < enTete) return const LegendeClassement();
        final service = services[i - enTete];
        return ServiceCard(
          service: service,
          rang: i - enTete + 1,
          onTap: () => context.push('/profile/${service.prestataireId}'),
        );
      },
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'Aucun prestataire dans votre zone',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          const Text('Essayez d\'élargir le rayon de recherche'),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.location_off, size: 64, color: Colors.red.shade300),
          const SizedBox(height: 16),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Réessayer'),
          ),
        ],
      ),
    );
  }
}
