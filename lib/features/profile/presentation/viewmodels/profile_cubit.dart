import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../domain/entities/prestataire_profile.dart';
import '../../domain/repositories/profile_repository.dart';

abstract class ProfileState extends Equatable {
  @override List<Object?> get props => [];
}

class ProfileInitial extends ProfileState {}
class ProfileLoading extends ProfileState {}

class ProfileLoaded extends ProfileState {
  final PrestataireProfile profile;
  final PrestataireStats? stats;
  ProfileLoaded(this.profile, {this.stats});
  @override List<Object?> get props => [profile.id, stats];
}

class ProfileError extends ProfileState {
  final String message;
  ProfileError(this.message);
  @override List<Object?> get props => [message];
}

class ProfileCubit extends Cubit<ProfileState> {
  final ProfileRepository _repository;

  ProfileCubit(this._repository) : super(ProfileInitial());

  Future<void> loadProfile(String userId) async {
    emit(ProfileLoading());
    try {
      final profile = await _repository.getProfile(userId);
      emit(ProfileLoaded(profile));
    } catch (_) {
      emit(ProfileError('Impossible de charger le profil'));
    }
  }

  Future<void> loadMyProfile() async {
    emit(ProfileLoading());
    try {
      final results = await Future.wait([
        _repository.getMyProfile(),
        _repository.getMesStats(),
      ]);
      emit(ProfileLoaded(
        results[0] as PrestataireProfile,
        stats: results[1] as PrestataireStats,
      ));
    } catch (_) {
      emit(ProfileError('Impossible de charger le profil'));
    }
  }

  Future<void> updateProfile({
    String? nom, String? telephone, String? photoUrl, String? quartierId,
  }) async {
    final current = state;
    if (current is! ProfileLoaded) return;
    emit(ProfileLoading());
    try {
      final updated = await _repository.updateProfile(
        nom: nom, telephone: telephone, photoUrl: photoUrl, quartierId: quartierId,
      );
      emit(ProfileLoaded(updated));
    } catch (_) {
      emit(ProfileError('Erreur lors de la mise à jour'));
    }
  }

  Future<void> submitEvaluation({
    required String evalueId,
    required int note,
    String? commentaire,
  }) async {
    try {
      await _repository.submitEvaluation(
        evalueId: evalueId, note: note, commentaire: commentaire,
      );
      await loadProfile(evalueId);
    } catch (_) {
      emit(ProfileError('Erreur lors de l\'envoi de l\'évaluation'));
    }
  }
}
