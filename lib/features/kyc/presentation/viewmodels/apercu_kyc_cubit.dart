import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../domain/entities/statut_kyc.dart';
import '../../domain/repositories/kyc_repository.dart';

sealed class EtatApercuKyc extends Equatable {
  const EtatApercuKyc();

  @override
  List<Object?> get props => [];
}

final class ApercuKycChargement extends EtatApercuKyc {
  const ApercuKycChargement();
}

final class ApercuKycCharge extends EtatApercuKyc {
  const ApercuKycCharge(this.statut);

  final StatutKyc statut;

  @override
  List<Object?> get props => [statut];
}

/// Statut illisible pour l'instant : la page de vérification reste accessible et dira pourquoi.
final class ApercuKycIndisponible extends EtatApercuKyc {
  const ApercuKycIndisponible();
}

/// Statut de la vérification d'identité, résumé sur le profil du prestataire. Relu au retour de la
/// page de vérification, qui a pu le changer.
class ApercuKycCubit extends Cubit<EtatApercuKyc> {
  ApercuKycCubit(this._depot) : super(const ApercuKycChargement());

  final KycRepository _depot;

  bool _lectureEnCours = false;

  /// Lit le statut ; un seul appel à la fois. Pendant une relecture, le statut connu reste affiché ;
  /// si elle échoue, il cède la place à « indisponible » plutôt que de rester affiché périmé.
  Future<void> charger() async {
    if (_lectureEnCours) return;
    _lectureEnCours = true;
    if (state is ApercuKycIndisponible) emit(const ApercuKycChargement());
    try {
      final dossier = await _depot.consulter();
      if (!isClosed) emit(ApercuKycCharge(dossier.statut));
    } catch (erreur, pile) {
      if (isClosed) return;
      if (erreur is! Failure) addError(erreur, pile);
      emit(const ApercuKycIndisponible());
    } finally {
      _lectureEnCours = false;
    }
  }
}
