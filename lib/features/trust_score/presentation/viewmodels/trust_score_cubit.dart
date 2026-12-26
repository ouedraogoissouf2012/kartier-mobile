import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/cause_echec_chargement.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/trust_score.dart';
import '../../domain/repositories/trust_score_repository.dart';

sealed class TrustScoreState extends Equatable {
  const TrustScoreState();

  @override
  List<Object?> get props => [];
}

final class TrustScoreInitial extends TrustScoreState {
  const TrustScoreInitial();
}

final class TrustScoreLoading extends TrustScoreState {
  const TrustScoreLoading();
}

final class TrustScoreLoaded extends TrustScoreState {
  const TrustScoreLoaded(this.trustScore);

  final TrustScore trustScore;

  @override
  List<Object?> get props => [trustScore];
}

final class TrustScoreError extends TrustScoreState {
  const TrustScoreError(this.cause);

  final CauseEchecChargement cause;

  @override
  List<Object?> get props => [cause];
}

/// Score de confiance d'un prestataire, lu indépendamment de son profil : un échec ici
/// n'empêche pas d'afficher le reste de la page.
class TrustScoreCubit extends Cubit<TrustScoreState> {
  TrustScoreCubit(this._depot) : super(const TrustScoreInitial());

  final TrustScoreRepository _depot;

  /// Dernier prestataire demandé, pour [recharger].
  String? _prestataireId;

  /// Ignoré si une lecture est déjà en cours.
  Future<void> charger(String prestataireId) async {
    if (state is TrustScoreLoading) return;
    _prestataireId = prestataireId;
    emit(const TrustScoreLoading());
    try {
      final trustScore = await _depot.getTrustScore(prestataireId);
      if (isClosed) return;
      emit(TrustScoreLoaded(trustScore));
    } catch (erreur, pile) {
      if (isClosed) return;
      // Une Failure est un échec attendu (réseau, 404…). Toute autre erreur est une anomalie :
      // signalée à l'observateur des blocs, et l'écran reste présentable.
      if (erreur is! Failure) addError(erreur, pile);
      emit(TrustScoreError(CauseEchecChargement.depuis(erreur)));
    }
  }

  /// Nouvelle tentative pour le dernier prestataire demandé ; sans effet avant tout chargement.
  Future<void> recharger() async {
    final prestataireId = _prestataireId;
    if (prestataireId != null) await charger(prestataireId);
  }
}
