import 'package:dio/dio.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/failure_depuis_dio.dart';
import '../../domain/entities/dossier_kyc.dart';
import '../../domain/entities/piece_identite.dart';
import '../../domain/entities/statut_kyc.dart';
import '../../domain/repositories/kyc_repository.dart';
import '../datasources/kyc_remote_datasource.dart';
import '../models/dossier_kyc_model.dart';

class KycRepositoryImpl implements KycRepository {
  const KycRepositoryImpl(this._remote);

  final KycRemoteDatasource _remote;

  @override
  Future<DossierKyc> consulter() async => _decoder(await _transporter(_remote.consulter));

  @override
  Future<DossierKyc> soumettre(PieceIdentite piece, {void Function(double part)? progression}) async {
    final corps = await _transporter(() => _remote.soumettre(
          octets: piece.octets,
          nomFichier: 'piece-identite.${piece.format.extension}',
          typeMime: piece.format.typeMime,
          progression: progression == null ? null : (envoyes, total) => _signaler(progression, envoyes, total),
        ));
    final dossier = _decoder(corps);
    // Le serveur rend le dossier qu'il vient d'enregistrer, en attente d'examen. Tout autre statut
    // contredit l'envoi : rien n'est tenu pour envoyé.
    if (dossier.statut != StatutKyc.enAttente) {
      throw ServerFailure('Envoi de la pièce : dossier ${dossier.statut.name} reçu au lieu d’un dossier en attente');
    }
    return dossier;
  }

  /// Part envoyée, de 0 à 1 ; rien tant que la taille totale est inconnue (Dio passe alors -1).
  static void _signaler(void Function(double part) progression, int envoyes, int total) {
    if (total <= 0) return;
    progression((envoyes / total).clamp(0.0, 1.0));
  }

  /// Erreur de transport traduite en [Failure] typée.
  static Future<T> _transporter<T>(Future<T> Function() echange) async {
    try {
      return await echange();
    } on DioException catch (erreur) {
      throw failureDepuisDio(erreur);
    }
  }

  /// Réponse incohérente traduite en [ServerFailure] : jamais de dossier inventé.
  static DossierKyc _decoder(Object? corps) {
    try {
      return DossierKycModel.depuisJson(corps);
    } on FormatException catch (erreur) {
      throw ServerFailure('Dossier KYC illisible : ${erreur.message}');
    }
  }
}
