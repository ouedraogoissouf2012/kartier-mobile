import 'package:dio/dio.dart';

import '../../../../core/network/failure_depuis_dio.dart';
import '../../domain/entities/prestataire_profile.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../../services/domain/entities/service_offert.dart';
import '../datasources/profile_remote_datasource.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  final ProfileRemoteDatasource _remote;

  const ProfileRepositoryImpl(this._remote);

  // Les trois lectures de la page profil (#7) échouent avec une Failure typée, pour que la page
  // distingue l'absence de réseau. La mise à jour et l'évaluation propagent encore des
  // DioException : leur conversion relève de #30.

  @override
  Future<PrestataireProfile> getProfile(String userId) =>
      _lire(() async => _mapProfile(await _remote.getProfile(userId)));

  @override
  Future<PrestataireProfile> getMyProfile() =>
      _lire(() async => _mapProfile(await _remote.getMyProfile()));

  Future<T> _lire<T>(Future<T> Function() lecture) async {
    try {
      return await lecture();
    } on DioException catch (erreur) {
      throw failureDepuisDio(erreur);
    }
  }

  @override
  Future<PrestataireProfile> updateProfile({
    String? nom,
    String? telephone,
    String? photoUrl,
    String? quartierId,
  }) async {
    final data = await _remote.updateProfile(
      nom: nom,
      telephone: telephone,
      photoUrl: photoUrl,
      quartierId: quartierId,
    );
    return _mapProfile(data);
  }

  @override
  Future<PrestataireStats> getMesStats() => _lire(() async {
        final data = await _remote.getMesStats();
        return PrestataireStats(
          totalDemandes: data['totalDemandes'] as int? ?? 0,
          demandesAcceptees: data['demandesAcceptees'] as int? ?? 0,
          demandesTerminees: data['demandesTerminees'] as int? ?? 0,
          demandesRefusees: data['demandesRefusees'] as int? ?? 0,
          tauxAcceptation: data['tauxAcceptation'] as int? ?? 0,
        );
      });

  @override
  Future<void> submitEvaluation({
    required String evalueId,
    required int note,
    String? commentaire,
    String? demandeId,
  }) {
    return _remote.submitEvaluation(
      evalueId: evalueId,
      note: note,
      commentaire: commentaire,
      demandeId: demandeId,
    );
  }

  PrestataireProfile _mapProfile(Map<String, dynamic> json) {
    final services = (json['services'] as List? ?? []).map((s) {
      return ServiceOffert(
        id: s['id'] as String,
        prestataireId: json['id'] as String,
        prestataireNom: json['nom'] as String? ?? '',
        categorie: CategorieService.fromApi(s['categorie'] as String),
        titre: s['titre'] as String,
        description: s['description'] as String?,
        tarif: (s['tarif'] as num?)?.toDouble(),
        disponible: s['disponible'] as bool? ?? true,
      );
    }).toList();

    final evaluations = (json['evaluations'] as List? ?? []).map((e) {
      return Evaluation(
        id: e['id'] as String,
        evaluateurNom: e['evaluateurNom'] as String? ?? '',
        note: e['note'] as int,
        commentaire: e['commentaire'] as String?,
        createdAt: DateTime.parse(e['createdAt'] as String),
      );
    }).toList();

    return PrestataireProfile(
      id: json['id'] as String,
      nom: json['nom'] as String,
      email: json['email'] as String,
      telephone: json['telephone'] as String?,
      photoUrl: json['photoUrl'] as String?,
      quartierNom: json['quartierNom'] as String?,
      noteMoyenne: (json['noteMoyenne'] as num?)?.toDouble(),
      nbEvaluations: json['nbEvaluations'] as int? ?? 0,
      services: services,
      evaluations: evaluations,
    );
  }
}
