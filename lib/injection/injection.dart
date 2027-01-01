import 'dart:async';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:path_provider/path_provider.dart';

import '../core/configuration/configuration_serveur.dart';
import '../core/network/api_client.dart';
import '../core/plateforme/reglages_application.dart';
import '../features/auth/data/datasources/auth_remote_datasource.dart';
import '../features/auth/data/repositories/auth_repository_impl.dart';
import '../features/auth/domain/repositories/auth_repository.dart';
import '../features/auth/domain/usecases/login_usecase.dart';
import '../features/auth/domain/usecases/register_usecase.dart';
import '../features/auth/presentation/viewmodels/auth_cubit.dart';
import '../features/chat/data/datasources/chat_remote_datasource.dart';
import '../features/chat/data/datasources/message_vocal_remote_datasource.dart';
import '../features/chat/data/repositories/chat_repository_impl.dart';
import '../features/chat/data/repositories/message_vocal_repository_impl.dart';
import '../features/chat/data/services/enregistreur_vocal_record.dart';
import '../features/chat/data/services/fichiers_vocaux_cache.dart';
import '../features/chat/data/services/lecteur_audio_audioplayers.dart';
import '../features/chat/data/services/minuteur_systeme.dart';
import '../features/chat/domain/repositories/chat_repository.dart';
import '../features/chat/domain/repositories/message_vocal_repository.dart';
import '../features/chat/domain/services/enregistreur_vocal.dart';
import '../features/chat/domain/services/fichiers_vocaux.dart';
import '../features/chat/domain/services/lecteur_audio.dart';
import '../features/chat/domain/services/minuteur.dart';
import '../features/kyc/data/datasources/kyc_remote_datasource.dart';
import '../features/kyc/data/repositories/kyc_repository_impl.dart';
import '../features/kyc/data/services/acquisition_photo_image_picker.dart';
import '../features/kyc/data/services/preparateur_piece_image.dart';
import '../features/kyc/domain/repositories/kyc_repository.dart';
import '../features/kyc/domain/services/acquisition_photo.dart';
import '../features/kyc/domain/services/preparateur_piece.dart';
import '../features/profile/data/datasources/profile_remote_datasource.dart';
import '../features/profile/data/repositories/profile_repository_impl.dart';
import '../features/profile/domain/repositories/profile_repository.dart';
import '../features/revue/data/datasources/revue_remote_datasource.dart';
import '../features/revue/data/repositories/revue_repository_impl.dart';
import '../features/revue/domain/repositories/revue_repository.dart';
import '../features/services/data/datasources/service_remote_datasource.dart';
import '../features/services/data/repositories/service_repository_impl.dart';
import '../features/services/data/services/localisation_geolocator.dart';
import '../features/services/domain/repositories/service_repository.dart';
import '../features/services/domain/services/localisation_appareil.dart';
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
import '../core/hors_ligne/cache_lectures.dart';
import '../core/hors_ligne/cache_lectures_coffre.dart';
import '../core/hors_ligne/coffre_local.dart';
import '../core/hors_ligne/donnees_locales.dart';
import '../core/hors_ligne/lecteur_avec_cache.dart';
import '../core/hors_ligne/planificateur.dart';
import '../core/hors_ligne/signaux_reprise.dart';
import '../features/chat/data/repositories/file_envois_coffre.dart';
import '../features/chat/data/services/expediteur_messages_http.dart';
import '../features/chat/domain/services/relais_envois.dart';

final GetIt getIt = GetIt.instance;

/// [configuration] : adresse du serveur de cette compilation, validée au démarrage (#22).
Future<void> configureDependencies(ConfigurationServeur configuration) async {
  // ── Core ──────────────────────────────────────────────────────────────────
  const storage = FlutterSecureStorage();
  getIt.registerSingleton<FlutterSecureStorage>(storage);
  getIt.registerSingleton<ConfigurationServeur>(configuration);
  getIt.registerSingleton<ApiClient>(ApiClient(storage, configuration: configuration));
  getIt.registerSingleton<ReglagesApplication>(const ReglagesApplicationSysteme());

  // ── Auth ──────────────────────────────────────────────────────────────────
  getIt.registerFactory<AuthRemoteDatasource>(
    () => AuthRemoteDatasource(getIt<ApiClient>().dio),
  );
  getIt.registerFactory<AuthRepository>(
    () => AuthRepositoryImpl(getIt(), getIt(), donneesLocales: getIt()),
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
  getIt.registerSingleton<LocalisationAppareil>(const LocalisationGeolocator());

  // ── Chat ──────────────────────────────────────────────────────────────────
  getIt.registerFactory<ChatRemoteDatasource>(
    () => ChatRemoteDatasource(getIt<ApiClient>().dio, configuration: getIt()),
  );
  getIt.registerFactory<ChatRepository>(
    () => ChatRepositoryImpl(getIt(), getIt(), lecteur: getIt(), relais: getIt()),
  );

  // ── Messages vocaux du chat (#13) ─────────────────────────────────────────
  getIt.registerSingleton<FichiersVocaux>(FichiersVocauxCache());
  getIt.registerSingleton<Minuteur>(const MinuteurSysteme());
  getIt.registerFactory<MessageVocalRemoteDatasource>(
    () => MessageVocalRemoteDatasource(getIt<ApiClient>().dio),
  );
  getIt.registerFactory<MessageVocalRepository>(
    () => MessageVocalRepositoryImpl(getIt()),
  );
  // Un enregistreur et un lecteur par conversation ouverte, libérés à sa fermeture.
  getIt.registerFactory<EnregistreurVocal>(() => EnregistreurVocalRecord(getIt()));
  getIt.registerFactory<LecteurAudio>(LecteurAudioAudioplayers.new);

  // ── Demandes ──────────────────────────────────────────────────────────────
  getIt.registerFactory<DemandeRemoteDatasource>(
    () => DemandeRemoteDatasource(getIt<ApiClient>().dio),
  );
  getIt.registerFactory<DemandeRepository>(
    () => DemandeRepositoryImpl(getIt(), lecteur: getIt()),
  );

  // ── Profile ───────────────────────────────────────────────────────────────
  getIt.registerFactory<ProfileRemoteDatasource>(
    () => ProfileRemoteDatasource(getIt<ApiClient>().dio),
  );
  getIt.registerFactory<ProfileRepository>(
    () => ProfileRepositoryImpl(getIt(), lecteur: getIt()),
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

  // ── Vérification d'identité (KYC, #12) ───────────────────────────────────
  getIt.registerFactory<KycRemoteDatasource>(
    () => KycRemoteDatasource(getIt<ApiClient>().dio),
  );
  getIt.registerFactory<KycRepository>(
    () => KycRepositoryImpl(getIt()),
  );
  getIt.registerLazySingleton<AcquisitionPhoto>(AcquisitionPhotoImagePicker.new);
  getIt.registerSingleton<PreparateurPiece>(const PreparateurPieceImage());

  // ── Trust Score ───────────────────────────────────────────────────────────
  getIt.registerFactory<TrustScoreRemoteDatasource>(
    () => TrustScoreRemoteDatasource(getIt<ApiClient>().dio),
  );
  getIt.registerFactory<TrustScoreRepository>(
    () => TrustScoreRepositoryImpl(getIt()),
  );

  _configurerHorsLigne(storage);
}

/// Hors ligne (#15) : coffre local chiffré (copies des lectures, file d'envoi des messages), et file
/// d'envoi démarrée sans attendre (elle se recharge du disque puis envoie ce qui attend).
void _configurerHorsLigne(FlutterSecureStorage storage) {
  final coffre = CoffreLocal(
    cle: CleCoffre(storage),
    repertoire: _repertoireDuCoffre,
    boites: const {CacheLecturesCoffre.nomBoite, FileEnvoisCoffre.nomBoite},
  );
  getIt.registerSingleton<CoffreLocal>(coffre);
  getIt.registerSingleton<CacheLectures>(CacheLecturesCoffre(coffre));
  getIt.registerSingleton<LecteurAvecCache>(LecteurAvecCache(getIt()));

  final relais = RelaisEnvois(
    file: FileEnvoisCoffre(coffre),
    // Une datasource à elle : seule sa partie REST sert, jamais la connexion temps réel des écrans.
    expediteur: ExpediteurMessagesHttp(ChatRemoteDatasource(getIt<ApiClient>().dio, configuration: getIt())),
    planificateur: const PlanificateurSysteme(),
    reprises: () => SignauxRepriseSysteme.duSysteme().reprises,
  );
  getIt.registerSingleton<RelaisEnvois>(relais);
  getIt.registerSingleton<DonneesLocales>(
    DonneesLocalesCoffre(coffre: coffre, stockage: storage, memoires: [relais]),
  );
  unawaited(relais.demarrer());
}

/// Dossier privé de l'application (`files/hors_ligne` sur Android), hors du cache que le système
/// peut vider : un message en attente d'envoi n'y est jamais perdu.
Future<String> _repertoireDuCoffre() async =>
    '${(await getApplicationSupportDirectory()).path}${Platform.pathSeparator}hors_ligne';
