import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';

import '../core/network/api_client.dart';
import '../features/auth/data/datasources/auth_remote_datasource.dart';
import '../features/auth/data/repositories/auth_repository_impl.dart';
import '../features/auth/domain/repositories/auth_repository.dart';
import '../features/auth/domain/usecases/login_usecase.dart';
import '../features/auth/domain/usecases/register_usecase.dart';
import '../features/auth/presentation/viewmodels/auth_cubit.dart';
import '../features/chat/data/datasources/chat_remote_datasource.dart';
import '../features/chat/data/repositories/chat_repository_impl.dart';
import '../features/chat/domain/repositories/chat_repository.dart';
import '../features/profile/data/datasources/profile_remote_datasource.dart';
import '../features/profile/data/repositories/profile_repository_impl.dart';
import '../features/profile/domain/repositories/profile_repository.dart';
import '../features/revue/data/datasources/revue_remote_datasource.dart';
import '../features/revue/data/repositories/revue_repository_impl.dart';
import '../features/revue/domain/repositories/revue_repository.dart';
import '../features/services/data/datasources/service_remote_datasource.dart';
import '../features/services/data/repositories/service_repository_impl.dart';
import '../features/services/domain/repositories/service_repository.dart';
import '../features/services/domain/usecases/search_services_usecase.dart';
import '../features/demandes/data/datasources/demande_remote_datasource.dart';
import '../features/demandes/data/repositories/demande_repository_impl.dart';
import '../features/demandes/domain/repositories/demande_repository.dart';
import '../features/notifications/data/datasources/notification_remote_datasource.dart';
import '../features/notifications/data/repositories/notification_repository_impl.dart';
import '../features/notifications/domain/repositories/notification_repository.dart';
import '../features/trust_score/data/datasources/trust_score_remote_datasource.dart';
import '../features/trust_score/data/repositories/trust_score_repository_impl.dart';
import '../features/trust_score/domain/repositories/trust_score_repository.dart';

final GetIt getIt = GetIt.instance;

Future<void> configureDependencies() async {
  // ── Core ──────────────────────────────────────────────────────────────────
  const storage = FlutterSecureStorage();
  getIt.registerSingleton<FlutterSecureStorage>(storage);
  getIt.registerSingleton<ApiClient>(ApiClient(storage));

  // ── Auth ──────────────────────────────────────────────────────────────────
  getIt.registerFactory<AuthRemoteDatasource>(
    () => AuthRemoteDatasource(getIt<ApiClient>().dio),
  );
  getIt.registerFactory<AuthRepository>(
    () => AuthRepositoryImpl(getIt(), getIt()),
  );
  getIt.registerFactory<LoginUseCase>(() => LoginUseCase(getIt()));
  getIt.registerFactory<RegisterUseCase>(() => RegisterUseCase(getIt()));
  getIt.registerFactory<AuthCubit>(
    () => AuthCubit(
      loginUseCase: getIt(),
      registerUseCase: getIt(),
      authRepository: getIt(),
    ),
  );

  // ── Services ──────────────────────────────────────────────────────────────
  getIt.registerFactory<ServiceRemoteDatasource>(
    () => ServiceRemoteDatasource(getIt<ApiClient>().dio),
  );
  getIt.registerFactory<ServiceRepository>(
    () => ServiceRepositoryImpl(getIt()),
  );
  getIt.registerFactory<SearchServicesUseCase>(
    () => SearchServicesUseCase(getIt()),
  );

  // ── Chat ──────────────────────────────────────────────────────────────────
  getIt.registerFactory<ChatRemoteDatasource>(
    () => ChatRemoteDatasource(getIt<ApiClient>().dio),
  );
  getIt.registerFactory<ChatRepository>(
    () => ChatRepositoryImpl(getIt(), getIt()),
  );

  // ── Demandes ──────────────────────────────────────────────────────────────
  getIt.registerFactory<DemandeRemoteDatasource>(
    () => DemandeRemoteDatasource(getIt<ApiClient>().dio),
  );
  getIt.registerFactory<DemandeRepository>(
    () => DemandeRepositoryImpl(getIt()),
  );

  // ── Profile ───────────────────────────────────────────────────────────────
  getIt.registerFactory<ProfileRemoteDatasource>(
    () => ProfileRemoteDatasource(getIt<ApiClient>().dio),
  );
  getIt.registerFactory<ProfileRepository>(
    () => ProfileRepositoryImpl(getIt()),
  );

  // ── Revue en double aveugle d'une demande terminée ───────────────────────
  getIt.registerFactory<RevueRemoteDatasource>(
    () => RevueRemoteDatasource(getIt<ApiClient>().dio),
  );
  getIt.registerFactory<RevueRepository>(
    () => RevueRepositoryImpl(getIt()),
  );

  // ── Notifications ─────────────────────────────────────────────────────────
  getIt.registerFactory<NotificationRemoteDatasource>(
    () => NotificationRemoteDatasource(getIt<ApiClient>().dio),
  );
  getIt.registerFactory<NotificationRepository>(
    () => NotificationRepositoryImpl(getIt()),
  );

  // ── Trust Score ───────────────────────────────────────────────────────────
  getIt.registerFactory<TrustScoreRemoteDatasource>(
    () => TrustScoreRemoteDatasource(getIt<ApiClient>().dio),
  );
  getIt.registerFactory<TrustScoreRepository>(
    () => TrustScoreRepositoryImpl(getIt()),
  );
}
