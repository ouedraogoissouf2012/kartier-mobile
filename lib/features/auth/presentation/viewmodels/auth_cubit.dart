import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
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

class AuthError extends AuthState {
  final String message;

  AuthError(this.message);

  @override
  List<Object?> get props => [message];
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

  /// Restaure la session si un token valide existe en stockage local.
  Future<void> restoreSession() async {
    final token = await _authRepository.getToken();
    if (token == null) return;

    try {
      final user = await _authRepository.getCurrentUser();
      if (user != null) {
        emit(AuthAuthenticated(user: user, token: token));
      }
    } catch (_) {
      // Token expiré ou invalide — on reste sur AuthInitial
      await _authRepository.logout();
    }
  }

  Future<void> login({required String email, required String password}) async {
    emit(AuthLoading());
    try {
      final result = await _loginUseCase.execute(email: email, password: password);
      emit(AuthAuthenticated(user: result.user, token: result.token));
    } on Exception catch (e) {
      emit(AuthError(_parseError(e)));
    }
  }

  Future<void> register({
    required String nom,
    required String email,
    required String telephone,
    required String password,
    required UserRole role,
  }) async {
    emit(AuthLoading());
    try {
      final result = await _registerUseCase.execute(
        nom: nom,
        email: email,
        telephone: telephone,
        password: password,
        role: role,
      );
      emit(AuthAuthenticated(user: result.user, token: result.token));
    } on Exception catch (e) {
      emit(AuthError(_parseError(e)));
    }
  }

  Future<void> logout() async {
    await _authRepository.logout();
    emit(AuthInitial());
  }

  String _parseError(Exception e) {
    final msg = e.toString().toLowerCase();
    if (msg.contains('401') || msg.contains('unauthorized')) {
      return 'Email ou mot de passe incorrect';
    }
    if (msg.contains('409') || msg.contains('conflict')) {
      return 'Un compte existe déjà avec cet email';
    }
    if (msg.contains('connection') || msg.contains('network')) {
      return 'Pas de connexion internet';
    }
    return 'Une erreur est survenue, réessayez';
  }
}
