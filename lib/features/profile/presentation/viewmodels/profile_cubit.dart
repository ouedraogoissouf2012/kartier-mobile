import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/error/cause_echec_chargement.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/hors_ligne/lecture.dart';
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

  /// D'où vient le profil affiché (#15) : copie locale quand le serveur est indisponible (mon
  /// profil seulement).
  final Provenance provenance;

  ProfileLoaded(this.profile, {this.stats, this.provenance = const DuServeur()});
  @override List<Object?> get props => [profile.id, stats, provenance];
}

class ProfileError extends ProfileState {
  final String message;
  ProfileError(this.message);
  @override List<Object?> get props => [message];
}

/// Échec du chargement d'un profil, avec sa cause : la page en tire son message et propose de
/// réessayer quand c'est utile. Reste une [ProfileError] pour les écrans qui ne lisent que le
/// message.
class ProfileLoadError extends ProfileError {
  final CauseEchecChargement cause;
  ProfileLoadError(this.cause) : super('Impossible de charger le profil');
  @override List<Object?> get props => [cause];
}

class ProfileCubit extends Cubit<ProfileState> {
  final ProfileRepository _repository;

  ProfileCubit(this._repository) : super(ProfileInitial());

  Future<void> loadProfile(String userId) =>
      _charger(() async => ProfileLoaded(await _repository.getProfile(userId)));

  Future<void> loadMyProfile() => _charger(() async {
        // Future.wait rend l'échec d'origine (une Failure) : la page en tire sa cause.
        final resultats = await Future.wait<Object>([_repository.getMyProfile(), _repository.getMesStats()]);
        final profil = resultats[0] as Lecture<PrestataireProfile>;
        final stats = resultats[1] as Lecture<PrestataireStats>;
        return ProfileLoaded(
          profil.donnees,
          stats: stats.donnees,
          provenance: provenanceCombinee([profil.provenance, stats.provenance]),
        );
      });

  Future<void> _charger(Future<ProfileLoaded> Function() lecture) async {
    emit(ProfileLoading());
    try {
      final charge = await lecture();
      if (isClosed) return;
      emit(charge);
    } catch (erreur, pile) {
      if (isClosed) return;
      // Une Failure est un échec attendu (réseau, 404…). Toute autre erreur (corps non JSON,
      // champ manquant…) est une anomalie : signalée à l'observateur des blocs, et la page
      // sort quand même du chargement.
      if (erreur is! Failure) addError(erreur, pile);
      emit(ProfileLoadError(CauseEchecChargement.depuis(erreur)));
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
}
