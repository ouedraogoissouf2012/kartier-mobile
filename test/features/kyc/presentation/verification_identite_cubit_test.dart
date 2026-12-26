import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/echec_photo.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/source_photo.dart';
import 'package:kartier_mobile/features/kyc/presentation/viewmodels/verification_identite_cubit.dart';

import '../../../helpers/etats_emis.dart';
import '../fakes/dossiers_kyc_exemples.dart';
import '../fakes/fakes_kyc.dart';

/// Observateur qui retient les erreurs signalées par les cubits (anomalies).
class _Observateur extends BlocObserver {
  final List<Object> erreurs = [];

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    erreurs.add(error);
    super.onError(bloc, error, stackTrace);
  }
}

void main() {
  late FakeKycRepository depot;
  late FakeAcquisitionPhoto acquisition;
  late FakePreparateurPiece preparateur;
  late FakeReglagesApplication reglages;
  late _Observateur observateur;
  late BlocObserver observateurDOrigine;

  setUp(() {
    observateurDOrigine = Bloc.observer;
    observateur = _Observateur();
    Bloc.observer = observateur; // capturé à la construction du cubit
    depot = FakeKycRepository();
    acquisition = FakeAcquisitionPhoto();
    preparateur = FakePreparateurPiece();
    reglages = FakeReglagesApplication();
  });

  tearDown(() => Bloc.observer = observateurDOrigine);

  VerificationIdentiteCubit cubit() {
    final c = VerificationIdentiteCubit(
      depot: depot,
      acquisition: acquisition,
      preparateur: preparateur,
      reglages: reglages,
    );
    addTearDown(c.close);
    return c;
  }

  /// Cubit chargé sur [dossier] (non soumis par défaut), photo prête si [avecPhoto].
  Future<VerificationIdentiteCubit> pret({bool avecPhoto = false}) async {
    final c = cubit();
    await c.charger();
    if (avecPhoto) await c.choisirPhoto(SourcePhoto.camera);
    return c;
  }

  group('charger', () {
    test('état initial, puis chargement, puis le dossier du serveur sans photo', () async {
      depot.dossier = dossierRefuse();
      final c = cubit();
      expect(c.state, const VerificationInitiale());

      final etats = await etatsEmisPendant(c, c.charger);

      expect(etats, [
        const VerificationChargement(),
        VerificationAffichee(dossierRefuse(), const AucunePiece()),
      ]);
      expect(depot.consultations, 1);
    });

    test('sans effet pendant un chargement et une fois le dossier affiché', () async {
      depot.consultationRetenue = Completer<void>();
      final c = cubit();
      final premier = c.charger();
      await c.charger();
      depot.consultationRetenue!.complete();
      await premier;
      await c.charger();

      expect(depot.consultations, 1);
    });

    for (final (cas, erreur, cause) in <(String, Object, CauseEchecDossier)>[
      ('hors ligne', const NetworkFailure(), CauseEchecDossier.horsLigne),
      ('session expirée (401)', const UnauthorizedFailure(), CauseEchecDossier.sessionExpiree),
      ('compte qui n’est pas prestataire (403)', const ForbiddenFailure(), CauseEchecDossier.accesRefuse),
      ('erreur du serveur', const ServerFailure('Réponse HTTP 500'), CauseEchecDossier.inconnue),
    ]) {
      test('échec : $cas', () async {
        depot.erreurConsultation = erreur;
        final c = cubit();

        await c.charger();

        expect(c.state, VerificationEchec(cause));
        expect(observateur.erreurs, isEmpty, reason: 'une Failure est un échec attendu');
      });
    }

    test('erreur imprévue : présentée comme inconnue et signalée à l’observateur', () async {
      depot.erreurConsultation = StateError('bogue');
      final c = cubit();

      await c.charger();

      expect(c.state, const VerificationEchec(CauseEchecDossier.inconnue));
      expect(observateur.erreurs.single, isA<StateError>());
    });

    test('nouvelle tentative après un échec : relit le dossier', () async {
      depot.erreurConsultation = const NetworkFailure();
      final c = cubit();
      await c.charger();
      depot.erreurConsultation = null;

      await c.charger();

      expect(c.state, const VerificationAffichee(dossierNonSoumis, AucunePiece()));
      expect(depot.consultations, 2);
    });

    test('peutReessayer : hors ligne et inconnue seulement', () {
      expect(
        [for (final cause in CauseEchecDossier.values) if (cause.peutReessayer) cause],
        [CauseEchecDossier.horsLigne, CauseEchecDossier.inconnue],
      );
    });

    test('page fermée pendant la lecture : rien n’est émis après la fermeture', () async {
      depot.consultationRetenue = Completer<void>();
      final c = cubit();
      final lecture = c.charger();
      await c.close();
      depot.consultationRetenue!.complete();

      await lecture;

      expect(observateur.erreurs, isEmpty);
    });
  });

  group('photo perdue (application arrêtée pendant la prise de vue)', () {
    test('retrouvée au chargement : préparée et proposée, son fichier consommé', () async {
      acquisition.photoPerdue = photoBrute(7);
      final c = cubit();

      final etats = await etatsEmisPendant(c, c.charger);

      expect(etats, [
        const VerificationChargement(),
        const VerificationAffichee(dossierNonSoumis, AucunePiece()),
        const VerificationAffichee(dossierNonSoumis, PreparationPiece()),
        VerificationAffichee(dossierNonSoumis, PiecePrete(preparateur.piece)),
      ]);
      expect(preparateur.photosPreparees.single, photoBrute(7));
    });

    test('envoi impossible (examen en cours) : la photo est consommée, effacée, et pas proposée', () async {
      depot.dossier = dossierEnAttente();
      acquisition.photoPerdue = photoBrute(7);
      final c = cubit();

      await c.charger();

      expect(acquisition.recuperations, 1);
      expect(acquisition.photoPerdue, isNull);
      expect(preparateur.photosPreparees, isEmpty);
      expect(c.state, VerificationAffichee(dossierEnAttente(), const AucunePiece()));
    });

    test('retrouvée pendant qu’une nouvelle prise de vue est ouverte : consommée, pas proposée ; la nouvelle '
        'photo l’emporte', () async {
      acquisition.photoPerdue = photoBrute(7);
      acquisition.recuperationRetenue = Completer<void>();
      acquisition.priseRetenue = Completer<void>();
      acquisition.photo = photoBrute(9);
      final c = cubit();
      final chargement = c.charger();
      await Future<void>.delayed(Duration.zero);
      final prise = c.choisirPhoto(SourcePhoto.camera);

      acquisition.recuperationRetenue!.complete();
      await chargement;
      expect(preparateur.photosPreparees, isEmpty, reason: 'la photo perdue n’est pas proposée');
      expect(acquisition.photoPerdue, isNull, reason: 'mais elle est consommée');
      acquisition.priseRetenue!.complete();
      await prise;

      expect(preparateur.photosPreparees, [photoBrute(9)]);
      expect(c.state, VerificationAffichee(dossierNonSoumis, PiecePrete(preparateur.piece)));
    });

    test('rien de perdu : aucune préparation', () async {
      final c = cubit();

      await c.charger();

      expect(acquisition.recuperations, 1);
      expect(preparateur.photosPreparees, isEmpty);
    });

    test('échec de la prise de vue interrompue : rien à reprendre, rien n’est affiché', () async {
      acquisition.erreurPhotoPerdue = const AccesCameraRefuse();
      final c = cubit();

      await c.charger();

      expect(c.state, const VerificationAffichee(dossierNonSoumis, AucunePiece()));
      expect(observateur.erreurs, isEmpty);
    });

    test('dossier illisible : la photo perdue n’est pas lue (elle le sera au prochain chargement réussi)', () async {
      depot.erreurConsultation = const NetworkFailure();
      acquisition.photoPerdue = photoBrute(7);
      final c = cubit();

      await c.charger();

      expect(acquisition.recuperations, 0);
    });
  });

  group('choisirPhoto', () {
    for (final source in SourcePhoto.values) {
      test('$source : préparation, puis la pièce prête à l’envoi', () async {
        final c = await pret();

        final etats = await etatsEmisPendant(c, () => c.choisirPhoto(source));

        expect(etats, [
          const VerificationAffichee(dossierNonSoumis, PreparationPiece()),
          VerificationAffichee(dossierNonSoumis, PiecePrete(preparateur.piece)),
        ]);
        expect(acquisition.prises, [source]);
        expect(preparateur.photosPreparees.single, acquisition.photo);
      });
    }

    test('après un refus : une nouvelle pièce peut être préparée', () async {
      depot.dossier = dossierRefuse();
      final c = await pret();

      await c.choisirPhoto(SourcePhoto.galerie);

      expect(c.state, VerificationAffichee(dossierRefuse(), PiecePrete(preparateur.piece)));
    });

    for (final (cas, dossier) in [('examen en cours', dossierEnAttente()), ('identité vérifiée', dossierValide())]) {
      test('$cas : aucune photo demandée', () async {
        depot.dossier = dossier;
        final c = await pret();

        await c.choisirPhoto(SourcePhoto.camera);

        expect(acquisition.prises, isEmpty);
        expect(c.state, VerificationAffichee(dossier, const AucunePiece()));
      });
    }

    test('dossier pas encore chargé : rien', () async {
      final c = cubit();

      await c.choisirPhoto(SourcePhoto.camera);

      expect(acquisition.prises, isEmpty);
      expect(c.state, const VerificationInitiale());
    });

    test('l’utilisateur renonce : l’état ne change pas, la photo déjà prête reste', () async {
      final c = await pret(avecPhoto: true);
      final avant = c.state;
      acquisition.photo = null;

      final etats = await etatsEmisPendant(c, () => c.choisirPhoto(SourcePhoto.galerie));

      expect(etats, isEmpty);
      expect(c.state, avant);
    });

    test('second appui pendant que l’appareil photo est ouvert : ignoré', () async {
      final c = await pret();
      acquisition.priseRetenue = Completer<void>();
      final premiere = c.choisirPhoto(SourcePhoto.camera);

      await c.choisirPhoto(SourcePhoto.galerie);
      acquisition.priseRetenue!.complete();
      await premiere;

      expect(acquisition.prises, [SourcePhoto.camera]);
    });

    test('second appui pendant la préparation : ignoré', () async {
      final c = await pret();
      preparateur.preparationRetenue = Completer<void>();
      final premiere = c.choisirPhoto(SourcePhoto.camera);
      await Future<void>.delayed(Duration.zero);
      expect((c.state as VerificationAffichee).etape, const PreparationPiece());

      await c.choisirPhoto(SourcePhoto.galerie);
      preparateur.preparationRetenue!.complete();
      await premiere;

      expect(acquisition.prises, [SourcePhoto.camera]);
    });

    for (final echec in <EchecPhoto>[
      const AccesCameraRefuse(),
      const AucuneCamera(),
      const PhotoIntrouvable(),
    ]) {
      test('photo non obtenue ($echec) : aucune pièce, l’échec affiché', () async {
        final c = await pret(avecPhoto: true);
        acquisition.erreur = echec;

        await c.choisirPhoto(SourcePhoto.camera);

        expect(c.state, VerificationAffichee(dossierNonSoumis, AucunePiece(echec: echec)));
        expect(preparateur.photosPreparees, hasLength(1), reason: 'seule la première photo a été préparée');
      });
    }

    for (final echec in <EchecPhoto>[
      const PhotoIllisible(),
      const PhotoTropGrande(largeur: 12000, hauteur: 9000),
      const PieceTropVolumineuse(6000000),
    ]) {
      test('photo non préparée ($echec) : aucune pièce, l’échec affiché', () async {
        final c = await pret();
        preparateur.erreur = echec;

        await c.choisirPhoto(SourcePhoto.galerie);

        expect(c.state, VerificationAffichee(dossierNonSoumis, AucunePiece(echec: echec)));
      });
    }

    test('échec imprévu de la préparation : photo tenue pour illisible à l’écran, anomalie signalée', () async {
      final c = await pret();
      preparateur.erreur = StateError('isolat arrêté');

      await c.choisirPhoto(SourcePhoto.galerie);

      expect(c.state, const VerificationAffichee(dossierNonSoumis, AucunePiece(echec: PhotoIntrouvable())));
      expect(observateur.erreurs.single, isA<StateError>());
    });

    test('nouvelle photo réussie : l’échec précédent disparaît', () async {
      final c = await pret();
      acquisition.erreur = const AucuneCamera();
      await c.choisirPhoto(SourcePhoto.camera);
      acquisition.erreur = null;

      await c.choisirPhoto(SourcePhoto.galerie);

      expect(c.state, VerificationAffichee(dossierNonSoumis, PiecePrete(preparateur.piece)));
    });

    test('page fermée pendant la préparation : rien n’est émis après la fermeture', () async {
      final c = await pret();
      preparateur.preparationRetenue = Completer<void>();
      final choix = c.choisirPhoto(SourcePhoto.camera);
      await Future<void>.delayed(Duration.zero);
      await c.close();
      preparateur.preparationRetenue!.complete();

      await choix;

      expect(observateur.erreurs, isEmpty);
    });
  });

  group('retirerPhoto', () {
    test('photo prête : retirée de l’écran (et de la mémoire du cubit)', () async {
      final c = await pret(avecPhoto: true);

      c.retirerPhoto();

      expect(c.state, const VerificationAffichee(dossierNonSoumis, AucunePiece()));
    });

    test('sans photo : rien', () async {
      final c = await pret();

      final etats = await etatsEmisPendant(c, () async => c.retirerPhoto());

      expect(etats, isEmpty);
    });
  });

  group('envoyer', () {
    test('envoi en cours avec sa progression, puis le dossier en attente rendu par le serveur', () async {
      final c = await pret(avecPhoto: true);
      final piece = preparateur.piece;

      late ResultatEnvoi resultat;
      final etats = await etatsEmisPendant(c, () async => resultat = await c.envoyer());

      expect(etats, [
        VerificationAffichee(dossierNonSoumis, EnvoiPiece(piece)),
        VerificationAffichee(dossierNonSoumis, EnvoiPiece(piece, part: 0.5)),
        VerificationAffichee(dossierNonSoumis, EnvoiPiece(piece, part: 1.0)),
        VerificationAffichee(dossierEnAttente(), const AucunePiece()),
      ]);
      expect(resultat, const EnvoiReussi());
      expect(depot.soumissions.single, same(piece));
    });

    test('rien à envoyer, ou envoi impossible : ignoré, aucune requête', () async {
      final c = await pret();

      expect(await c.envoyer(), const EnvoiIgnore());
      expect(depot.soumissions, isEmpty);
    });

    test('second appui pendant l’envoi : ignoré', () async {
      final c = await pret(avecPhoto: true);
      depot.soumissionRetenue = Completer<void>();
      final premier = c.envoyer();

      expect(await c.envoyer(), const EnvoiIgnore());
      depot.soumissionRetenue!.complete();
      expect(await premier, const EnvoiReussi());
      expect(depot.soumissions, hasLength(1));
    });

    test('taille inconnue (aucune progression) : envoi indéterminé, puis le dossier rendu', () async {
      final c = await pret(avecPhoto: true);
      depot.progressionSimulee = const [];

      final etats = await etatsEmisPendant(c, c.envoyer);

      expect(etats, [
        VerificationAffichee(dossierNonSoumis, EnvoiPiece(preparateur.piece)),
        VerificationAffichee(dossierEnAttente(), const AucunePiece()),
      ]);
    });

    test('progression signalée après la réponse : ignorée, l’état final reste', () async {
      final c = await pret(avecPhoto: true);
      await c.envoyer();
      final fin = c.state;

      depot.derniereProgression!(0.7);

      expect(c.state, fin);
    });

    test('progression signalée après la fermeture de la page : ignorée sans erreur', () async {
      final c = await pret(avecPhoto: true);
      depot.soumissionRetenue = Completer<void>();
      final envoi = c.envoyer();
      await Future<void>.delayed(Duration.zero);
      await c.close();

      depot.derniereProgression!(0.7);
      depot.soumissionRetenue!.complete();
      await envoi;

      expect(observateur.erreurs, isEmpty);
    });

    test('refus du serveur (409, examen déjà en cours) : dossier relu, photo abandonnée, motif rendu', () async {
      final c = await pret(avecPhoto: true);
      depot.erreurSoumission = const ConflictFailure('Votre pièce d’identité est en cours d’examen');
      depot.dossierApresRefus = dossierEnAttente();

      final resultat = await c.envoyer();

      expect(resultat, const EnvoiRefuse('Votre pièce d’identité est en cours d’examen'));
      expect(c.state, VerificationAffichee(dossierEnAttente(), const AucunePiece()));
      expect(depot.consultations, 2);
    });

    test('409 mais le dossier relu permet encore l’envoi : la photo reste prête', () async {
      final c = await pret(avecPhoto: true);
      depot.erreurSoumission = const ConflictFailure();

      final resultat = await c.envoyer();

      expect(resultat, const EnvoiRefuse(null));
      expect(c.state, VerificationAffichee(dossierNonSoumis, PiecePrete(preparateur.piece)));
    });

    test('409 et relecture impossible : le dossier affiché reste, photo gardée', () async {
      final c = await pret(avecPhoto: true);
      depot.erreurSoumission = const ConflictFailure('Conflit');
      depot.erreurConsultation = const NetworkFailure();

      final resultat = await c.envoyer();

      expect(resultat, const EnvoiRefuse('Conflit'));
      expect(c.state, VerificationAffichee(dossierNonSoumis, PiecePrete(preparateur.piece)));
    });

    for (final (cas, erreur, echec) in <(String, Object, EchecEnvoi)>[
      ('hors ligne', const NetworkFailure(), const EchecEnvoi(CauseEchecEnvoi.horsLigne)),
      (
        'format refusé (400)',
        const ValidationFailure('Format non accepté'),
        const EchecEnvoi(CauseEchecEnvoi.pieceRefusee, motif: 'Format non accepté'),
      ),
      (
        'pas un formulaire multipart (415, défaut de l’application) : motif technique non repris',
        const UnsupportedMediaTypeFailure('Type de contenu non pris en charge : attendu multipart/form-data'),
        const EchecEnvoi(CauseEchecEnvoi.inconnue),
      ),
      (
        'format refusé sans motif lisible (400)',
        const ValidationFailure(),
        const EchecEnvoi(CauseEchecEnvoi.pieceRefusee),
      ),
      (
        'trop volumineuse (413)',
        const PayloadTooLargeFailure('Le document dépasse la taille maximale de 5 Mo'),
        const EchecEnvoi(CauseEchecEnvoi.tropVolumineuse, motif: 'Le document dépasse la taille maximale de 5 Mo'),
      ),
      ('session expirée (401)', const UnauthorizedFailure(), const EchecEnvoi(CauseEchecEnvoi.sessionExpiree)),
      ('compte client ou désactivé (403)', const ForbiddenFailure(), const EchecEnvoi(CauseEchecEnvoi.accesRefuse)),
      ('erreur du serveur', const ServerFailure('Réponse HTTP 500'), const EchecEnvoi(CauseEchecEnvoi.inconnue)),
    ]) {
      test('échec : $cas, photo gardée avec l’échec, dossier inchangé', () async {
        final c = await pret(avecPhoto: true);
        depot.erreurSoumission = erreur;

        final resultat = await c.envoyer();

        expect(resultat, EnvoiEchoue(echec));
        expect(c.state, VerificationAffichee(dossierNonSoumis, PiecePrete(preparateur.piece, echec: echec)));
        expect(depot.consultations, 1, reason: 'seul un 409 fait relire le dossier');
        expect(observateur.erreurs, isEmpty);
      });
    }

    test('erreur imprévue : inconnue, anomalie signalée', () async {
      final c = await pret(avecPhoto: true);
      depot.erreurSoumission = StateError('bogue');

      expect(await c.envoyer(), const EnvoiEchoue(EchecEnvoi(CauseEchecEnvoi.inconnue)));
      expect(observateur.erreurs.single, isA<StateError>());
    });

    test('nouvelle tentative après un échec réseau : même pièce, réussite', () async {
      final c = await pret(avecPhoto: true);
      depot.erreurSoumission = const NetworkFailure();
      await c.envoyer();
      depot.erreurSoumission = null;

      expect(await c.envoyer(), const EnvoiReussi());
      expect(depot.soumissions, hasLength(2));
      expect(depot.soumissions.last, same(depot.soumissions.first));
    });

    test('peutReessayer : hors ligne et inconnue seulement (une pièce refusée doit être remplacée)', () {
      expect(
        [for (final cause in CauseEchecEnvoi.values) if (cause.peutReessayer) cause],
        [CauseEchecEnvoi.horsLigne, CauseEchecEnvoi.inconnue],
      );
    });

    test('pendant que l’appareil photo est ouvert : envoi ignoré', () async {
      final c = await pret(avecPhoto: true);
      acquisition.priseRetenue = Completer<void>();
      final prise = c.choisirPhoto(SourcePhoto.camera);

      expect(await c.envoyer(), const EnvoiIgnore());
      acquisition.priseRetenue!.complete();
      await prise;
      expect(depot.soumissions, isEmpty);
    });

    test('page fermée pendant l’envoi : ignoré, rien n’est émis après la fermeture', () async {
      final c = await pret(avecPhoto: true);
      depot.soumissionRetenue = Completer<void>();
      final envoi = c.envoyer();
      await c.close();
      depot.soumissionRetenue!.complete();

      expect(await envoi, const EnvoiIgnore());
      expect(observateur.erreurs, isEmpty);
    });

    test('page fermée pendant un refus 409 : ignoré', () async {
      final c = await pret(avecPhoto: true);
      depot.erreurSoumission = const ConflictFailure();
      depot.soumissionRetenue = Completer<void>();
      final envoi = c.envoyer();
      await c.close();
      depot.soumissionRetenue!.complete();

      expect(await envoi, const EnvoiIgnore());
      expect(observateur.erreurs, isEmpty);
    });

    test('page fermée pendant un échec : ignoré', () async {
      final c = await pret(avecPhoto: true);
      depot.erreurSoumission = const NetworkFailure();
      depot.soumissionRetenue = Completer<void>();
      final envoi = c.envoyer();
      await c.close();
      depot.soumissionRetenue!.complete();

      expect(await envoi, const EnvoiIgnore());
      expect(observateur.erreurs, isEmpty);
    });
  });

  group('ouvrirReglages', () {
    test('ouvre la page de l’application dans les réglages', () async {
      final c = await pret();

      expect(await c.ouvrirReglages(), isTrue);
      expect(reglages.ouvertures, 1);
    });

    test('page impossible à ouvrir : faux', () async {
      reglages.resultat = false;
      final c = await pret();

      expect(await c.ouvrirReglages(), isFalse);
    });

    test('le greffon lève une exception : faux, anomalie signalée, rien ne remonte à l’écran', () async {
      reglages.erreur = StateError('greffon absent');
      final c = await pret();

      expect(await c.ouvrirReglages(), isFalse);
      expect(observateur.erreurs.single, isA<StateError>());
    });
  });
}
