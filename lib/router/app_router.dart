import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../core/constants/app_constants.dart';
import '../features/auth/presentation/viewmodels/auth_cubit.dart';
import '../features/auth/presentation/views/login_page.dart';
import '../features/auth/presentation/views/register_page.dart';
import '../core/plateforme/reglages_application.dart';
import '../features/chat/domain/repositories/chat_repository.dart';
import '../features/chat/domain/repositories/message_vocal_repository.dart';
import '../features/chat/domain/services/enregistreur_vocal.dart';
import '../features/chat/domain/services/fichiers_vocaux.dart';
import '../features/chat/domain/services/lecteur_audio.dart';
import '../features/chat/domain/services/minuteur.dart';
import '../features/chat/presentation/viewmodels/chat_cubit.dart';
import '../features/chat/presentation/viewmodels/enregistrement_vocal_cubit.dart';
import '../features/chat/presentation/viewmodels/lecture_vocale_cubit.dart';
import '../features/chat/presentation/views/chat_page.dart';
import '../features/home/presentation/views/home_page.dart';
import '../features/kyc/presentation/viewmodels/verification_identite_cubit.dart';
import '../features/kyc/presentation/views/verification_identite_page.dart';
import '../features/notifications/domain/repositories/notification_repository.dart';
import '../features/notifications/presentation/viewmodels/notifications_cubit.dart';
import '../features/notifications/presentation/views/notifications_page.dart';
import '../features/profile/domain/repositories/profile_repository.dart';
import '../features/profile/presentation/viewmodels/profile_cubit.dart';
import '../features/profile/presentation/views/edit_profile_page.dart';
import '../features/profile/presentation/views/prestataire_profile_page.dart';
import '../features/chat/presentation/views/chat_open_page.dart';
import '../features/services/presentation/views/create_service_page.dart';
import '../features/demandes/presentation/views/create_demande_page.dart';
import '../features/demandes/presentation/views/mes_demandes_page.dart';
import '../features/demandes/presentation/views/demandes_recues_page.dart';
import '../features/services/domain/entities/service_offert.dart';
import '../features/trust_score/domain/repositories/trust_score_repository.dart';
import '../features/trust_score/presentation/viewmodels/trust_score_cubit.dart';
import '../injection/injection.dart';

class AppRouter {
  final AuthCubit _authCubit;
  late final GoRouter router;

  AppRouter(this._authCubit) {
    router = GoRouter(
      initialLocation: AppConstants.loginRoute,
      refreshListenable: _AuthNotifier(_authCubit),
      redirect: (context, state) {
        final isAuthenticated = _authCubit.state is AuthAuthenticated;
        final isAuthRoute = state.matchedLocation.startsWith('/auth');

        if (!isAuthenticated && !isAuthRoute) return AppConstants.loginRoute;
        if (isAuthenticated && isAuthRoute) return AppConstants.homeRoute;
        return null;
      },
      routes: [
        // ── Auth ────────────────────────────────────────────────────────────
        GoRoute(
          path: AppConstants.loginRoute,
          builder: (_, __) => const LoginPage(),
        ),
        GoRoute(
          path: AppConstants.registerRoute,
          builder: (_, __) => const RegisterPage(),
        ),

        // ── Home (shell avec onglets) ────────────────────────────────────────
        GoRoute(
          path: AppConstants.homeRoute,
          builder: (_, __) => const HomePage(),
        ),

        // ── Notifications ────────────────────────────────────────────────────
        GoRoute(
          path: AppConstants.notificationsRoute,
          builder: (_, __) => BlocProvider(
            create: (_) => NotificationsCubit(getIt<NotificationRepository>()),
            child: const NotificationsPage(),
          ),
        ),

        // ── Vérification d'identité du prestataire (KYC, #12) ────────────────
        GoRoute(
          path: AppConstants.verificationIdentiteRoute,
          builder: (_, __) => BlocProvider(
            create: (_) => VerificationIdentiteCubit(
              depot: getIt(),
              acquisition: getIt(),
              preparateur: getIt(),
              reglages: getIt(),
            ),
            child: const VerificationIdentitePage(),
          ),
        ),

        // ── Profile ──────────────────────────────────────────────────────────
        GoRoute(
          path: '/profile/edit',
          builder: (_, __) => BlocProvider(
            create: (_) => ProfileCubit(getIt<ProfileRepository>()),
            child: const EditProfilePage(),
          ),
        ),
        GoRoute(
          path: '/profile/:userId',
          builder: (_, state) {
            final userId = state.pathParameters['userId']!;
            return MultiBlocProvider(
              providers: [
                BlocProvider(create: (_) => ProfileCubit(getIt<ProfileRepository>())),
                BlocProvider(create: (_) => TrustScoreCubit(getIt<TrustScoreRepository>())),
              ],
              child: PrestataireProfilePage(prestataireId: userId),
            );
          },
        ),

        // ── Chat ─────────────────────────────────────────────────────────────
        GoRoute(
          path: '/chat/:conversationId',
          builder: (context, state) {
            final convId = state.pathParameters['conversationId']!;
            final interlocuteurNom =
                state.uri.queryParameters['nom'] ?? 'Conversation';
            final authState = _authCubit.state;
            final currentUserId =
                authState is AuthAuthenticated ? authState.user.id : '';
            return MultiBlocProvider(
              providers: [
                BlocProvider(
                  create: (_) => ChatCubit(
                    repository: getIt<ChatRepository>(),
                    conversationId: convId,
                    currentUserId: currentUserId,
                  ),
                ),
                // Messages vocaux (#13) : un enregistreur et un lecteur propres à la conversation.
                BlocProvider(
                  create: (_) => EnregistrementVocalCubit(
                    conversationId: convId,
                    enregistreur: getIt<EnregistreurVocal>(),
                    depot: getIt<MessageVocalRepository>(),
                    minuteur: getIt<Minuteur>(),
                    reglages: getIt<ReglagesApplication>(),
                  ),
                ),
                BlocProvider(
                  create: (_) => LectureVocaleCubit(
                    lecteur: getIt<LecteurAudio>(),
                    depot: getIt<MessageVocalRepository>(),
                    fichiers: getIt<FichiersVocaux>(),
                  ),
                ),
              ],
              child: ChatPage(
                conversationId: convId,
                interlocuteurNom: interlocuteurNom,
                currentUserId: currentUserId,
              ),
            );
          },
        ),

        // ── Chat (ouverture/création de conversation) ─────────────────────────
        GoRoute(
          path: '/chat/new',
          builder: (_, state) {
            final prestataireId = state.extra as String;
            return ChatOpenPage(prestataireId: prestataireId);
          },
        ),

        // ── Services ─────────────────────────────────────────────────────────
        GoRoute(
          path: '/services/create',
          builder: (_, __) => const CreateServicePage(),
        ),

        // ── Demandes ─────────────────────────────────────────────────────────
        GoRoute(
          path: '/demandes/creer',
          builder: (_, state) {
            final extra = state.extra as Map<String, dynamic>?;
            final categorieStr = extra?['categorie'] as String?;
            return CreateDemandePage(
              prestataireId:    extra?['prestataireId'] as String?,
              prestataireNom:   extra?['prestataireNom'] as String?,
              categorieInitiale: categorieStr != null
                  ? CategorieService.fromApi(categorieStr)
                  : null,
            );
          },
        ),
        GoRoute(
          path: '/demandes/mes-demandes',
          builder: (_, __) => const MesDemandesPage(),
        ),
        GoRoute(
          path: '/demandes/recues',
          builder: (_, __) => const DemandesRecuesPage(),
        ),
      ],
    );
  }
}

/// Notifie GoRouter à chaque changement d'état d'authentification.
class _AuthNotifier extends ChangeNotifier {
  StreamSubscription<dynamic>? _sub;

  _AuthNotifier(AuthCubit authCubit) {
    _sub = authCubit.stream.listen((_) => notifyListeners());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
