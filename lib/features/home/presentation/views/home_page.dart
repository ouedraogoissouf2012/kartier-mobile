import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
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
import '../../../trust_score/domain/repositories/trust_score_repository.dart';
import '../../../trust_score/presentation/viewmodels/trust_score_cubit.dart';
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
    const navy = Color(0xFF0D0D1A);
    const brand = Color(0xFFE07B39);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F4F0),
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Container(
            color: navy,
            child: SafeArea(
              bottom: false,
              child: SizedBox(
                height: 64,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      // Logo
                      Container(
                        width: 36, height: 36,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [brand, Color(0xFFC0622A)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: brand.withValues(alpha: 0.35),
                              blurRadius: 8, offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.location_city_rounded,
                          color: Colors.white, size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Kartier',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 20, fontWeight: FontWeight.w700,
                          letterSpacing: -0.5, color: Colors.white,
                        ),
                      ),
                      const Spacer(),

                      // Badge rôle
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isPrestataire
                              ? brand.withValues(alpha: 0.18)
                              : const Color(0x1A7DA87B),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isPrestataire
                                ? brand.withValues(alpha: 0.35)
                                : const Color(0x337DA87B),
                          ),
                        ),
                        child: Text(
                          isPrestataire ? 'Prestataire' : 'Client',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11, fontWeight: FontWeight.w700,
                            color: isPrestataire ? brand : const Color(0xFF7DA87B),
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Notifications
                      BlocBuilder<NotificationsCubit, NotificationsState>(
                        builder: (context, state) {
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              IconButton(
                                icon: Icon(
                                  Icons.notifications_outlined,
                                  color: Colors.white.withValues(alpha: 0.7),
                                  size: 22,
                                ),
                                onPressed: () async {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const NotificationsPage(),
                                    ),
                                  );
                                  if (context.mounted) {
                                    context.read<NotificationsCubit>().charger();
                                  }
                                },
                              ),
                              if (state.nonLues > 0)
                                Positioned(
                                  top: 6, right: 6,
                                  child: Container(
                                    width: 16, height: 16,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFF59E0B),
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      state.nonLues > 9 ? '9+' : '${state.nonLues}',
                                      style: GoogleFonts.plusJakartaSans(
                                        color: Colors.white, fontSize: 8,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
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
            MultiBlocProvider(
              providers: [
                BlocProvider(create: (_) => ProfileCubit(getIt<ProfileRepository>())),
                BlocProvider(create: (_) => TrustScoreCubit(getIt<TrustScoreRepository>())),
              ],
              child: isPrestataire
                  ? PrestataireProfilePage(prestataireId: userId, isOwnProfile: true)
                  : const _ClientProfileTab(),
            ),
          ],
        ),
        bottomNavigationBar: _KartierBottomNav(
          currentIndex: currentIndex,
          onIndexChanged: onIndexChanged,
        ),
      ),
    );
  }
}

// ── Bottom Navigation Premium ─────────────────────────────────────────────────

class _KartierBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onIndexChanged;

  const _KartierBottomNav({
    required this.currentIndex,
    required this.onIndexChanged,
  });

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF0D0D1A);
    const brand = Color(0xFFE07B39);

    final items = [
      const _NavItem(icon: Icons.search_outlined, activeIcon: Icons.search_rounded, label: 'Recherche'),
      const _NavItem(icon: Icons.chat_bubble_outline_rounded, activeIcon: Icons.chat_bubble_rounded, label: 'Messages'),
      const _NavItem(icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: 'Profil'),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: navy,
        boxShadow: [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 20,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: List.generate(items.length, (i) {
              final active = i == currentIndex;
              return Expanded(
                child: GestureDetector(
                  onTap: () => onIndexChanged(i),
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: active ? 44 : 36,
                        height: active ? 32 : 28,
                        decoration: BoxDecoration(
                          color: active
                              ? brand.withValues(alpha: 0.15)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          active ? items[i].activeIcon : items[i].icon,
                          color: active ? brand : Colors.white.withValues(alpha: 0.35),
                          size: 20,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        items[i].label,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10,
                          fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                          color: active ? brand : Colors.white.withValues(alpha: 0.35),
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _NavItem({required this.icon, required this.activeIcon, required this.label});
}

// ── Messages Tab ──────────────────────────────────────────────────────────────

class _MessagesTab extends StatelessWidget {
  final String currentUserId;

  const _MessagesTab({required this.currentUserId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F4F0),
      appBar: AppBar(
        title: Text(
          'Messages',
          style: GoogleFonts.spaceGrotesk(
            fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.3,
          ),
        ),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1A0A00),
        elevation: 0,
        scrolledUnderElevation: 1,
        shadowColor: const Color(0x12000000),
      ),
      body: BlocBuilder<ConversationsCubit, ConversationsState>(
        builder: (context, state) {
          if (state is ConversationsLoading || state is ConversationsInitial) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFFE07B39)),
            );
          }
          if (state is ConversationsError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline_rounded, size: 48, color: Colors.grey),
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
              color: const Color(0xFFE07B39),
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

// ── Profil Client Tab ─────────────────────────────────────────────────────────

class _ClientProfileTab extends StatelessWidget {
  const _ClientProfileTab();

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthCubit>().state;
    final user = authState is AuthAuthenticated ? authState.user : null;
    final initial = user?.nom.isNotEmpty == true ? user!.nom[0].toUpperCase() : '?';

    return Scaffold(
      backgroundColor: const Color(0xFFF7F4F0),
      body: CustomScrollView(
        slivers: [
          // Header sombre
          SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.fromLTRB(24, 48, 24, 32),
              decoration: const BoxDecoration(
                color: Color(0xFF0D0D1A),
              ),
              child: Column(
                children: [
                  // Avatar
                  Container(
                    width: 80, height: 80,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7DA87B), Color(0xFF5A8A58)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF7DA87B).withValues(alpha: 0.35),
                          blurRadius: 16, offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initial,
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 32, fontWeight: FontWeight.w700, color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    user?.nom ?? '',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 22, fontWeight: FontWeight.w700,
                      letterSpacing: -0.5, color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    user?.email ?? '',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0x1A7DA87B),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0x337DA87B)),
                    ),
                    child: Text(
                      'Client',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11, fontWeight: FontWeight.w700,
                        color: const Color(0xFF7DA87B), letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Actions
          SliverPadding(
            padding: const EdgeInsets.all(20),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _ProfileActionTile(
                  icon: Icons.inbox_outlined,
                  label: 'Mes demandes',
                  onTap: () => context.push('/demandes/mes-demandes'),
                ),
                const SizedBox(height: 12),
                _ProfileActionTile(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: 'Mes messages',
                  onTap: () {},
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: () => context.read<AuthCubit>().logout(),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: Text(
                      'Se déconnecter',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14, fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade400,
                      side: BorderSide(color: Colors.red.shade200),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ProfileActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 36, height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFFCF0E8),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: const Color(0xFFE07B39), size: 18),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14, fontWeight: FontWeight.w600,
                    color: const Color(0xFF1A0A00),
                  ),
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: Colors.grey.shade400,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
