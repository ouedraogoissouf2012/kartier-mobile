import 'dart:async';
import 'dart:typed_data';

import 'package:kartier_mobile/core/plateforme/reglages_application.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/dossier_kyc.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/piece_identite.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/source_photo.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/statut_kyc.dart';
import 'package:kartier_mobile/features/kyc/domain/repositories/kyc_repository.dart';
import 'package:kartier_mobile/features/kyc/domain/services/acquisition_photo.dart';
import 'package:kartier_mobile/features/kyc/domain/services/preparateur_piece.dart';

import 'dossiers_kyc_exemples.dart';

/// Substitut en mémoire de [KycRepository] : il rend [dossier] à chaque consultation, et applique un
/// envoi comme le serveur (dossier en attente, date d'envoi fixe). Les erreurs programmées sont
/// levées telles quelles, à chaque appel ; les appels sont enregistrés.
class FakeKycRepository implements KycRepository {
  FakeKycRepository({DossierKyc? dossier}) : dossier = dossier ?? dossierNonSoumis;

  DossierKyc dossier;

  Object? erreurConsultation;
  Object? erreurSoumission;

  /// Dossier que le serveur montre après un refus de l'envoi (409) : la relecture le rend.
  DossierKyc? dossierApresRefus;

  /// Parts de progression signalées pendant l'envoi, avant sa réponse.
  List<double> progressionSimulee = const [0.5, 1.0];

  /// Retient la réponse de l'appel tant qu'il n'est pas complété.
  Completer<void>? consultationRetenue;
  Completer<void>? soumissionRetenue;

  int consultations = 0;
  final List<PieceIdentite> soumissions = [];

  /// Rappel de progression du dernier envoi, pour le rappeler hors de son déroulement normal.
  void Function(double part)? derniereProgression;

  @override
  Future<DossierKyc> consulter() async {
    consultations++;
    await consultationRetenue?.future;
    final erreur = erreurConsultation;
    if (erreur != null) throw erreur;
    return dossier;
  }

  @override
  Future<DossierKyc> soumettre(PieceIdentite piece, {void Function(double part)? progression}) async {
    soumissions.add(piece);
    derniereProgression = progression;
    for (final part in progressionSimulee) {
      progression?.call(part);
    }
    await soumissionRetenue?.future;
    final erreur = erreurSoumission;
    if (erreur != null) {
      final apresRefus = dossierApresRefus;
      if (apresRefus != null) dossier = apresRefus;
      throw erreur;
    }
    return dossier = DossierKyc(statut: StatutKyc.enAttente, formatPiece: piece.format, soumisLe: soumisLeExemple);
  }
}

/// Substitut de l'appareil photo et du sélecteur : rend [photo] (ou `null` si l'utilisateur renonce),
/// ou lève [erreur].
class FakeAcquisitionPhoto implements AcquisitionPhoto {
  Uint8List? photo = photoBrute();
  Object? erreur;

  /// Photo d'une prise de vue interrompue par l'arrêt de l'application.
  Uint8List? photoPerdue;
  Object? erreurPhotoPerdue;

  /// Retient la réponse de [prendre] (l'appareil photo est au premier plan).
  Completer<void>? priseRetenue;

  /// Retient la réponse de [recupererPhotoPerdue].
  Completer<void>? recuperationRetenue;

  final List<SourcePhoto> prises = [];
  int recuperations = 0;

  @override
  Future<Uint8List?> prendre(SourcePhoto source) async {
    prises.add(source);
    await priseRetenue?.future;
    final erreur = this.erreur;
    if (erreur != null) throw erreur;
    return photo;
  }

  @override
  Future<Uint8List?> recupererPhotoPerdue() async {
    recuperations++;
    await recuperationRetenue?.future;
    final erreur = erreurPhotoPerdue;
    if (erreur != null) throw erreur;
    final perdue = photoPerdue;
    photoPerdue = null; // une fois rendue, elle n'est plus récupérable
    return perdue;
  }
}

/// Substitut du préparateur : rend [piece] pour toute photo, ou lève [erreur].
class FakePreparateurPiece implements PreparateurPiece {
  PieceIdentite piece = pieceExemple();
  Object? erreur;

  /// Retient la préparation (décodage d'une grande photo).
  Completer<void>? preparationRetenue;

  final List<Uint8List> photosPreparees = [];

  @override
  Future<PieceIdentite> preparer(Uint8List photoBrute) async {
    photosPreparees.add(photoBrute);
    await preparationRetenue?.future;
    final erreur = this.erreur;
    if (erreur != null) throw erreur;
    return piece;
  }
}

class FakeReglagesApplication implements ReglagesApplication {
  bool resultat = true;
  Object? erreur;
  int ouvertures = 0;

  @override
  Future<bool> ouvrir() async {
    ouvertures++;
    final erreur = this.erreur;
    if (erreur != null) throw erreur;
    return resultat;
  }
}
