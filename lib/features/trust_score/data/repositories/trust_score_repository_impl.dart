import 'package:dio/dio.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/failure_depuis_dio.dart';
import '../../domain/entities/trust_score.dart';
import '../../domain/repositories/trust_score_repository.dart';
import '../datasources/trust_score_remote_datasource.dart';
import '../models/trust_score_model.dart';

class TrustScoreRepositoryImpl implements TrustScoreRepository {
  final TrustScoreRemoteDatasource _remote;

  const TrustScoreRepositoryImpl(this._remote);

  @override
  Future<TrustScore> getTrustScore(String prestataireId) async {
    final Object? corps;
    try {
      corps = await _remote.getTrustScore(prestataireId);
    } on DioException catch (erreur) {
      throw failureDepuisDio(erreur);
    }
    try {
      return TrustScoreModel.depuisJson(corps);
    } on FormatException catch (erreur) {
      throw ServerFailure('Trust Score illisible : ${erreur.message}');
    }
  }
}
