import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../auth/presentation/viewmodels/auth_cubit.dart';
import '../../../chat/domain/repositories/chat_repository.dart';
import '../../../chat/presentation/viewmodels/conversations_cubit.dart';
import '../../../chat/presentation/views/conversations_page.dart';
import '../../../notifications/presentation/notifications_cubit.dart';
import '../../../notifications/presentation/notifications_page.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../../profile/presentation/viewmodels/profile_cubit.dart';
import '../../../profile/presentation/views/prestataire_profile_page.dart';
import '../../../services/domain/usecases/search_services_usecase.dart';
import '../../../services/presentation/viewmodels/search_cubit.dart';
import '../../../services/presentation/views/search_page.dart';
import '../../../../core/network/api_client.dart';
import '../../../../injection/injection.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;
  late final NotificationsCubit _notifCubit;

  @override
  void initState() {
    super.initState();
    _notifCubit = NotificationsCubit(getIt<ApiClient>())..charger();
  }

  @override
  void dispose() {
    _notifCubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthCubit>().state;
    final userId = authState is AuthAuthenticated ? authState.user.id : '';
    final isPrestataire =
        authState is AuthAuthenticated && authState.user.isPrestataire;

    return BlocProvider.value(
      value: _notifCubit,
      child: _HomePageScaffold(
        currentIndex: _currentIndex,
        onIndexChanged: (i) => setState(() => _currentIndex = i),
        userId: userId,
        isPrestataire: isPrestataire,
      ),
    );
  }
}

class _HomePageScaffold extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onIndexChanged;
  final String userId;
  final bool isPrestataire;

  const _HomePageScaffold({
    required this.currentIndex,
    required this.onIndexChanged,
    required this.userId,
    required this.isPrestataire,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.location_city, size: 22, color: Colors.white),
            SizedBox(width: 8),
            Text('Kartier'),
          ],
        ),
        actions: [
          BlocBuilder<NotificationsCubit, NotificationsState>(
            builder: (context, state) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.notifications_outlined, color: Colors.white),
                        onPressed: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const NotificationsPage()),
                          );
                          if (context.mounted) {
                            context.read<NotificationsCubit>().charger();
                          }
                        },
                      ),
                    ),
                    if (state.nonLues > 0)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                          child: Text(
                            state.nonLues > 9 ? '9+' : '${state.nonLues}',
                            style: const TextStyle(
                              color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: IndexedStack(
        index: currentIndex,
        children: [
          BlocProvider(
            create: (_) => SearchCubit(getIt<SearchServicesUseCase>()),
            child: const SearchPage(),
          ),
          BlocProvider(
            create: (_) => ConversationsCubit(getIt<ChatRepository>())..load(),
            child: _MessagesTab(currentUserId: userId),
          ),
          BlocProvider(
            create: (_) => ProfileCubit(getIt<ProfileRepository>()),
            child: isPrestataire
                ? PrestataireProfilePage(prestataireId: userId, isOwnProfile: true)
                : const _ClientProfileTab(),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: onIndexChanged,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search),
            label: 'Recherche',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: 'Messages',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

class _MessagesTab extends StatelessWidget {
  final String currentUserId;

  const _MessagesTab({required this.currentUserId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: BlocBuilder<ConversationsCubit, ConversationsState>(
        builder: (context, state) {
          if (state is ConversationsLoading || state is ConversationsInitial) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state is ConversationsError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.grey),
                  const SizedBox(height: 16),
                  Text(state.message, style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => context.read<ConversationsCubit>().load(),
                    child: const Text('Réessayer'),
                  ),
                ],
              ),
            );
          }
          if (state is ConversationsLoaded) {
            return RefreshIndicator(
              onRefresh: () => context.read<ConversationsCubit>().load(),
              child: ConversationsPage(
                conversations: state.conversations,
                currentUserId: currentUserId,
                onTap: (conv) {
                  final interlocuteur = conv.interlocuteurNom(currentUserId);
                  context.push(
                    '/chat/${conv.id}?nom=${Uri.encodeComponent(interlocuteur)}',
                  );
                },
              ),
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }
}

class _ClientProfileTab extends StatelessWidget {
  const _ClientProfileTab();

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthCubit>().state;
    final user = authState is AuthAuthenticated ? authState.user : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Mon profil')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 40,
              child: Text(
                user?.nom.isNotEmpty == true
                    ? user!.nom[0].toUpperCase()
                    : '?',
                style: const TextStyle(fontSize: 32),
              ),
            ),
            const SizedBox(height: 16),
            Text(user?.nom ?? '', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(user?.email ?? '', style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 32),
            OutlinedButton.icon(
              onPressed: () => context.push('/demandes/mes-demandes'),
              icon: const Icon(Icons.inbox_outlined),
              label: const Text('Mes demandes'),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => context.read<AuthCubit>().logout(),
              icon: const Icon(Icons.logout),
              label: const Text('Se déconnecter'),
            ),
          ],
        ),
      ),
    );
  }
}
