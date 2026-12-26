import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/demande_inscription.dart';
import '../../domain/entities/user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/login_usecase.dart';
import '../../domain/usecases/register_usecase.dart';

// --- State ---
abstract class AuthState extends Equatable {
  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class AuthAuthenticated extends AuthState {
  final User user;
  final String token;

  AuthAuthenticated({required this.user, required this.token});

  @override
  List<Object?> get props => [user.id, token];
}

/// Cause d'un échec de connexion ou d'inscription, pour que chaque écran réagisse au bon
/// endroit (ex. signaler le champ email quand l'adresse est déjà utilisée).
enum CauseErreurAuth {
  /// 401 : email ou mot de passe refusé.
  identifiantsRefuses,

  /// 409 à l'inscription : un compte existe déjà avec cet email.
  emailDejaUtilise,

  /// 400 : saisie refusée par la validation du serveur.
  saisieRefusee,

  /// Serveur injoignable.
  horsLigne,

  /// Toute autre erreur (5xx…).
  inconnue;

  /// Texte présenté à l'utilisateur : jamais le détail technique de l'exception ni le
  /// message brut du serveur.
  String get message => switch (this) {
        CauseErreurAuth.identifiantsRefuses => 'Email ou mot de passe incorrect',
        CauseErreurAuth.emailDejaUtilise => 'Un compte existe déjà avec cet email',
        CauseErreurAuth.saisieRefusee =>
          'Certaines informations ont été refusées. Vérifiez le formulaire.',
        CauseErreurAuth.horsLigne => 'Pas de connexion internet',
        CauseErreurAuth.inconnue => 'Une erreur est survenue, réessayez',
      };
}

class AuthError extends AuthState {
  final CauseErreurAuth cause;

  AuthError(this.cause);

  String get message => cause.message;

  @override
  List<Object?> get props => [cause];
}

// --- Cubit ---
class AuthCubit extends Cubit<AuthState> {
  final LoginUseCase _loginUseCase;
  final RegisterUseCase _registerUseCase;
  final AuthRepository _authRepository;

  AuthCubit({
    required LoginUseCase loginUseCase,
    required RegisterUseCase registerUseCase,
    required AuthRepository authRepository,
  })  : _loginUseCase = loginUseCase,
        _registerUseCase = registerUseCase,
        _authRepository = authRepository,
        super(AuthInitial());

  /// Restaure la session si un token existe en stockage local.
  ///
  /// Seul un refus du jeton par le serveur (401, 403) ferme la session. Serveur injoignable ou
  /// réponse inexploitable (#25) : la session est gardée, en mode dégradé, avec l'utilisateur
  /// enregistré à la connexion (#15) ; sans lui, l'écran de connexion s'affiche mais le jeton est
  /// gardé, pour un prochain démarrage en ligne.
  Future<void> restoreSession() async {
    final token = await _authRepository.getToken();
    if (token == null) return;

    try {
      final user = await _authRepository.getCurrentUser();
      if (user != null && !isClosed) {
        emit(AuthAuthenticated(user: user, token: token));
      }
    } catch (erreur) {
      if (erreur is UnauthorizedFailure || erreur is ForbiddenFailure) {
        await _authRepository.logout();
        return;
      }
      final enregistre = await _utilisateurEnregistre();
      if (enregistre != null && !isClosed) emit(AuthAuthenticated(user: enregistre, token: token));
    }
  }

  Future<User?> _utilisateurEnregistre() async {
    try {
      return await _authRepository.getUtilisateurEnregistre();
    } catch (_) {
      // Stockage sécurisé illisible : pas de session hors ligne, l'utilisateur se reconnectera.
      return null;
    }
  }

  Future<void> login({required String email, required String password}) async {
    emit(AuthLoading());
    try {
      final result = await _loginUseCase.execute(email: email, password: password);
      emit(AuthAuthenticated(user: result.user, token: result.token));
    } on Exception catch (e) {
      emit(AuthError(_causeDe(e)));
    }
  }

  /// Crée le compte et ouvre sa session. Ignoré si une requête d'authentification est
  /// déjà en cours : un double envoi (bouton, touche « Terminé ») ne crée pas deux comptes.
  Future<void> register(DemandeInscription demande) async {
    if (state is AuthLoading) return;
    emit(AuthLoading());
    try {
      final result = await _registerUseCase.execute(demande);
      emit(AuthAuthenticated(user: result.user, token: result.token));
    } on Exception catch (e) {
      emit(AuthError(_causeDe(e)));
    }
  }

  Future<void> logout() async {
    await _authRepository.logout();
    emit(AuthInitial());
  }

  // Dette #30 : classement par le texte de l'exception, comme avant l'issue #6 (seul le cas
  // 400 est ajouté). Les repositories doivent convertir les DioException en Failure typées ;
  // ce classement disparaîtra alors.
  CauseErreurAuth _causeDe(Exception e) {
    final msg = e.toString().toLowerCase();
    if (msg.contains('401') || msg.contains('unauthorized')) {
      return CauseErreurAuth.identifiantsRefuses;
    }
    if (msg.contains('409') || msg.contains('conflict')) {
      return CauseErreurAuth.emailDejaUtilise;
    }
    if (msg.contains('400') || msg.contains('bad request')) {
      return CauseErreurAuth.saisieRefusee;
    }
    if (msg.contains('connection') || msg.contains('network')) {
      return CauseErreurAuth.horsLigne;
    }
    return CauseErreurAuth.inconnue;
  }
}
