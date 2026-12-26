import 'package:dio/dio.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/failure_depuis_dio.dart';
import '../../domain/entities/revue_demande.dart';
import '../../domain/entities/saisie_revue.dart';
import '../../domain/repositories/revue_repository.dart';
import '../datasources/revue_remote_datasource.dart';
import '../models/revue_demande_model.dart';

class RevueRepositoryImpl implements RevueRepository {
  const RevueRepositoryImpl(this._remote);

  final RevueRemoteDatasource _remote;

  @override
  Future<RevueDemande> consulter(String demandeId) async =>
      _decoder(demandeId, await _transporter(() => _remote.consulter(demandeId)));

  @override
  Future<RevueDemande> noter(String demandeId, SaisieRevue saisie) async => _decoder(
        demandeId,
        await _transporter(() => _remote.noter(demandeId, note: saisie.note, commentaire: saisie.commentaire)),
      );

  /// Erreur de transport traduite en [Failure] typée.
  static Future<T> _transporter<T>(Future<T> Function() echange) async {
    try {
      return await echange();
    } on DioException catch (erreur) {
      throw failureDepuisDio(erreur);
    }
  }

  /// Réponse incohérente, ou revue d'une autre demande que celle demandée, traduite en
  /// [ServerFailure] : jamais de donnée inventée.
  static RevueDemande _decoder(String demandeId, Object? corps) {
    final RevueDemande revue;
    try {
      revue = RevueDemandeModel.depuisJson(corps);
    } on FormatException catch (erreur) {
      throw ServerFailure('Revue illisible : ${erreur.message}');
    }
    if (revue.demandeId != demandeId) {
      throw ServerFailure('Revue de la demande ${revue.demandeId} reçue pour $demandeId');
    }
    return revue;
  }
}
