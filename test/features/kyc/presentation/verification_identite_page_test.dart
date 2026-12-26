import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/theme/couleurs_statut.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/echec_photo.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/source_photo.dart';
import 'package:kartier_mobile/features/kyc/presentation/libelles_kyc.dart';
import 'package:kartier_mobile/features/kyc/presentation/viewmodels/verification_identite_cubit.dart';
import 'package:kartier_mobile/features/kyc/presentation/views/verification_identite_page.dart';
import 'package:kartier_mobile/features/kyc/presentation/widgets/apercu_piece_identite.dart';
import 'package:kartier_mobile/features/kyc/presentation/widgets/carte_statut_kyc.dart';
import 'package:kartier_mobile/main.dart';

import '../../../helpers/accessibilite.dart';
import '../fakes/dossiers_kyc_exemples.dart';
import '../fakes/fakes_kyc.dart';

/// Défauts connus de la palette claire, suivis par #43 (titre blanc de l'AppBar sur `primary`, boutons pleins
/// et contournés en terracotta, 2,97:1) : tolérés pour ne pas masquer les nouveaux.
const _defautsConnusPaletteClaire = {
  LibellesKyc.titrePage,
  LibellesKyc.prendrePhoto,
  LibellesKyc.choisirGalerie,
  LibellesKyc.envoyer,
  LibellesKyc.reessayerEnvoi,
  LibellesKyc.reprendrePhoto,
  LibellesKyc.choisirAutre,
  LibellesKyc.reessayer,
};

DateTime _utc(DateTime instant) => instant.toUtc();

void main() {
  late FakeKycRepository depot;
  late FakeAcquisitionPhoto acquisition;
  late FakePreparateurPiece preparateur;
  late FakeReglagesApplication reglages;
  late VerificationIdentiteCubit cubit;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() {
    depot = FakeKycRepository();
    acquisition = FakeAcquisitionPhoto();
    preparateur = FakePreparateurPiece();
    reglages = FakeReglagesApplication();
    cubit = VerificationIdentiteCubit(
      depot: depot,
      acquisition: acquisition,
      preparateur: preparateur,
      reglages: reglages,
    );
  });

  tearDown(() => cubit.close());

  Future<void> ouvrir(
    WidgetTester tester, {
    ThemeData Function()? theme,
    double hauteur = 1600,
    double echelleTexte = 1,
    bool lectureRetenue = false,
  }) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = Size(360 * 3, hauteur * 3);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: (theme ?? buildTheme)(),
      builder: (context, enfant) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(echelleTexte)),
        child: enfant!,
      ),
      home: BlocProvider.value(value: cubit, child: const VerificationIdentitePage(versHeureLocale: _utc)),
    ));
    if (lectureRetenue) {
      await tester.pump();
    } else {
      await tester.pumpAndSettle();
    }
  }

  Finder bouton(String texte) =>
      find.ancestor(of: find.text(texte), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton));

  /// Amène [texte] à l'écran : la liste ne construit pas ce qui est loin hors de la vue (texte agrandi).
  Future<void> amener(WidgetTester tester, String texte) async {
    if (find.text(texte).evaluate().isEmpty) {
      await tester.scrollUntilVisible(find.text(texte), 200, scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(find.text(texte));
    await tester.pumpAndSettle();
  }

  Future<void> toucher(WidgetTester tester, String texte) async {
    await amener(tester, texte);
    await tester.tap(bouton(texte));
    await tester.pumpAndSettle();
  }

  group('chargement', () {
    testWidgets('pendant la lecture : indicateur annoncé, rien d’autre', (tester) async {
      final poignee = tester.ensureSemantics();
      depot.consultationRetenue = Completer<void>();

      await ouvrir(tester, lectureRetenue: true);

      expect(find.bySemanticsLabel(LibellesKyc.chargement), findsOneWidget);
      expect(find.byType(CarteStatutKyc), findsNothing);
      depot.consultationRetenue!.complete();
      await tester.pumpAndSettle();
      poignee.dispose();
    });

    for (final (cause, erreur, reessayable) in <(CauseEchecDossier, Failure, bool)>[
      (CauseEchecDossier.horsLigne, const NetworkFailure(), true),
      (CauseEchecDossier.sessionExpiree, const UnauthorizedFailure(), false),
      (CauseEchecDossier.accesRefuse, const ForbiddenFailure(), false),
      (CauseEchecDossier.inconnue, const ServerFailure('Réponse HTTP 500'), true),
    ]) {
      testWidgets('échec ($cause) : explication${reessayable ? ', et « Réessayer » qui relit' : ', sans « Réessayer »'}',
          (tester) async {
        depot.erreurConsultation = erreur;

        await ouvrir(tester);

        final (titre, message) = LibellesKyc.echecDossier(cause);
        expect(find.text(titre), findsOneWidget);
        expect(find.text(message), findsOneWidget);
        expect(bouton(LibellesKyc.reessayer), reessayable ? findsOneWidget : findsNothing);
        if (reessayable) {
          depot.erreurConsultation = null;
          await toucher(tester, LibellesKyc.reessayer);
          expect(depot.consultations, 2);
          expect(find.text('Identité non vérifiée'), findsOneWidget);
        }
      });
    }
  });

  group('statut du dossier', () {
    testWidgets('rien envoyé : invitation, conseils, deux façons d’obtenir la photo', (tester) async {
      await ouvrir(tester);

      expect(find.text('Identité non vérifiée'), findsOneWidget);
      expect(find.text(LibellesKyc.conseils), findsOneWidget);
      expect(find.text(LibellesKyc.confidentialite), findsOneWidget);
      expect(bouton(LibellesKyc.prendrePhoto), findsOneWidget);
      expect(bouton(LibellesKyc.choisirGalerie), findsOneWidget);
      expect(bouton(LibellesKyc.envoyer), findsNothing);
    });

    testWidgets('en attente : date d’envoi, aucune possibilité d’envoi', (tester) async {
      depot.dossier = dossierEnAttente();

      await ouvrir(tester);

      expect(find.text('Vérification en cours'), findsOneWidget);
      expect(find.textContaining('envoyée le 24 décembre 2026'), findsOneWidget);
      expect(find.text(LibellesKyc.titreSection), findsNothing);
      expect(find.byWidgetPredicate((w) => w is ButtonStyleButton), findsNothing);
    });

    testWidgets('vérifiée : date de la décision, aucune possibilité d’envoi', (tester) async {
      depot.dossier = dossierValide();

      await ouvrir(tester);

      expect(find.text('Identité vérifiée'), findsOneWidget);
      expect(find.text('Votre identité a été vérifiée le 24 décembre 2026.'), findsOneWidget);
      expect(find.text(LibellesKyc.titreSection), findsNothing);
    });

    testWidgets('refusée : motif de l’administrateur, puis l’envoi d’une nouvelle pièce', (tester) async {
      depot.dossier = dossierRefuse(motif: 'Pièce expirée');

      await ouvrir(tester);

      expect(find.text('Pièce refusée'), findsOneWidget);
      expect(find.text(LibellesKyc.titreMotif), findsOneWidget);
      expect(find.text('Pièce expirée'), findsOneWidget);
      expect(bouton(LibellesKyc.prendrePhoto), findsOneWidget);
    });

    testWidgets('titre du statut annoncé comme en-tête', (tester) async {
      final poignee = tester.ensureSemantics();
      await ouvrir(tester);

      expect(tester.getSemantics(find.text('Identité non vérifiée')), containsSemantics(isHeader: true));
      expect(tester.getSemantics(find.text(LibellesKyc.titreSection)), containsSemantics(isHeader: true));
      poignee.dispose();
    });
  });

  group('photo', () {
    for (final (libelle, source) in [
      (LibellesKyc.prendrePhoto, SourcePhoto.camera),
      (LibellesKyc.choisirGalerie, SourcePhoto.galerie),
    ]) {
      testWidgets('« $libelle » : photo prise ($source), aperçu et bouton d’envoi', (tester) async {
        final poignee = tester.ensureSemantics();
        await ouvrir(tester);

        await toucher(tester, libelle);

        expect(acquisition.prises, [source]);
        expect(find.bySemanticsLabel(LibellesKyc.apercu), findsOneWidget);
        expect(find.byType(ApercuPieceIdentite), findsOneWidget);
        expect(bouton(LibellesKyc.envoyer), findsOneWidget);
        expect(bouton(LibellesKyc.reprendrePhoto), findsOneWidget);
        expect(bouton(LibellesKyc.choisirAutre), findsOneWidget);
        expect(bouton(LibellesKyc.retirerPhoto), findsOneWidget);
        poignee.dispose();
      });
    }

    testWidgets('préparation en cours : annoncée, sans boutons', (tester) async {
      final poignee = tester.ensureSemantics();
      preparateur.preparationRetenue = Completer<void>();
      await ouvrir(tester);

      await tester.tap(bouton(LibellesKyc.prendrePhoto));
      await tester.pump();
      await tester.pump();

      expect(find.text(LibellesKyc.preparation), findsOneWidget);
      expect(bouton(LibellesKyc.prendrePhoto), findsNothing);
      expect(bouton(LibellesKyc.envoyer), findsNothing);
      preparateur.preparationRetenue!.complete();
      await tester.pumpAndSettle();
      poignee.dispose();
    });

    testWidgets('« Retirer la photo » : retour au choix de la photo', (tester) async {
      await ouvrir(tester);
      await toucher(tester, LibellesKyc.prendrePhoto);

      await toucher(tester, LibellesKyc.retirerPhoto);

      expect(find.byType(ApercuPieceIdentite), findsNothing);
      expect(bouton(LibellesKyc.prendrePhoto), findsOneWidget);
    });

    testWidgets('« Reprendre une photo » : nouvelle prise depuis l’aperçu', (tester) async {
      await ouvrir(tester);
      await toucher(tester, LibellesKyc.choisirGalerie);

      await toucher(tester, LibellesKyc.reprendrePhoto);

      expect(acquisition.prises, [SourcePhoto.galerie, SourcePhoto.camera]);
    });

    testWidgets('accès à l’appareil photo refusé : explication et « Ouvrir les réglages »', (tester) async {
      acquisition.erreur = const AccesCameraRefuse();
      await ouvrir(tester);

      await toucher(tester, LibellesKyc.prendrePhoto);
      expect(find.text(LibellesKyc.echecPhoto(const AccesCameraRefuse())), findsOneWidget);
      await toucher(tester, LibellesKyc.ouvrirReglages);

      expect(reglages.ouvertures, 1);
      expect(find.text(LibellesKyc.reglagesIndisponibles), findsNothing);
    });

    testWidgets('réglages impossibles à ouvrir : le chemin à suivre est indiqué', (tester) async {
      acquisition.erreur = const AccesCameraRefuse();
      reglages.resultat = false;
      await ouvrir(tester);
      await toucher(tester, LibellesKyc.prendrePhoto);

      await toucher(tester, LibellesKyc.ouvrirReglages);

      expect(find.text(LibellesKyc.reglagesIndisponibles), findsOneWidget);
    });

    for (final echec in <EchecPhoto>[
      const AucuneCamera(),
      const PhotoIntrouvable(),
      const PhotoIllisible(),
      const PhotoTropGrande(largeur: 12000, hauteur: 9000),
      const PieceTropVolumineuse(6000000),
    ]) {
      testWidgets('$echec : explication annoncée, sans lien vers les réglages, choix de nouveau possible',
          (tester) async {
        final poignee = tester.ensureSemantics();
        preparateur.erreur = echec is AucuneCamera || echec is PhotoIntrouvable ? null : echec;
        acquisition.erreur = echec is AucuneCamera || echec is PhotoIntrouvable ? echec : null;
        await ouvrir(tester);

        await toucher(tester, LibellesKyc.choisirGalerie);

        final message = find.text(LibellesKyc.echecPhoto(echec));
        expect(message, findsOneWidget);
        expect(
          tester.getSemantics(find.ancestor(of: message, matching: find.byType(Semantics)).first),
          containsSemantics(isLiveRegion: true),
        );
        expect(bouton(LibellesKyc.ouvrirReglages), findsNothing);
        expect(bouton(LibellesKyc.choisirGalerie), findsOneWidget);
        poignee.dispose();
      });
    }
  });

  group('envoi', () {
    testWidgets('en cours : progression affichée et annoncée, aucune action', (tester) async {
      final poignee = tester.ensureSemantics();
      depot.soumissionRetenue = Completer<void>();
      await ouvrir(tester);
      await toucher(tester, LibellesKyc.prendrePhoto);

      await tester.ensureVisible(bouton(LibellesKyc.envoyer));
      await tester.tap(bouton(LibellesKyc.envoyer));
      await tester.pump();

      expect(find.text('Envoi en cours : 100 %'), findsOneWidget);
      // Une seule annonce, maîtrisée : pas de « 100% » de l’indicateur en plus.
      expect(
        tester.getSemantics(find.bySemanticsLabel('Envoi en cours : 100 %')),
        containsSemantics(label: 'Envoi en cours : 100 %', value: '', isLiveRegion: true),
      );
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, 1.0);
      expect(find.byWidgetPredicate((w) => w is ButtonStyleButton), findsNothing);
      depot.soumissionRetenue!.complete();
      await tester.pumpAndSettle();
      poignee.dispose();
    });

    testWidgets('réussi : annonce, dossier en attente, plus aucune photo ni bouton d’envoi', (tester) async {
      await ouvrir(tester);
      await toucher(tester, LibellesKyc.prendrePhoto);

      await toucher(tester, LibellesKyc.envoyer);

      expect(find.text('Pièce envoyée : elle sera examinée par l’équipe Kartier.'), findsOneWidget);
      expect(find.text('Vérification en cours'), findsOneWidget);
      expect(find.byType(ApercuPieceIdentite), findsNothing);
      expect(find.text(LibellesKyc.titreSection), findsNothing);
      expect(depot.soumissions.single, same(preparateur.piece));
    });

    testWidgets('hors ligne : explication, photo gardée, « Réessayer l’envoi » qui réussit', (tester) async {
      depot.erreurSoumission = const NetworkFailure();
      await ouvrir(tester);
      await toucher(tester, LibellesKyc.prendrePhoto);

      await toucher(tester, LibellesKyc.envoyer);

      expect(find.text(LibellesKyc.echecEnvoi(const EchecEnvoi(CauseEchecEnvoi.horsLigne))), findsOneWidget);
      expect(find.byType(ApercuPieceIdentite), findsOneWidget);
      depot.erreurSoumission = null;
      await toucher(tester, LibellesKyc.reessayerEnvoi);
      expect(find.text('Vérification en cours'), findsOneWidget);
      expect(depot.soumissions, hasLength(2));
    });

    testWidgets('pièce refusée par le serveur (400) : son motif, et plus de bouton d’envoi pour cette photo',
        (tester) async {
      depot.erreurSoumission = const ValidationFailure('Format non accepté : JPEG, PNG ou PDF');
      await ouvrir(tester);
      await toucher(tester, LibellesKyc.prendrePhoto);

      await toucher(tester, LibellesKyc.envoyer);

      expect(find.text('Format non accepté : JPEG, PNG ou PDF'), findsOneWidget);
      expect(bouton(LibellesKyc.envoyer), findsNothing);
      expect(bouton(LibellesKyc.reessayerEnvoi), findsNothing);
      expect(bouton(LibellesKyc.choisirAutre), findsOneWidget);
    });

    testWidgets('refus 409 : motif annoncé et dossier relu affiché', (tester) async {
      depot.erreurSoumission = const ConflictFailure('Votre pièce d’identité est en cours d’examen');
      depot.dossierApresRefus = dossierEnAttente();
      await ouvrir(tester);
      await toucher(tester, LibellesKyc.prendrePhoto);

      await toucher(tester, LibellesKyc.envoyer);

      expect(find.text('Votre pièce d’identité est en cours d’examen'), findsOneWidget);
      expect(find.text('Vérification en cours'), findsOneWidget);
      expect(find.byType(ApercuPieceIdentite), findsNothing);
    });
  });

  group('vie privée', () {
    testWidgets('l’image de l’aperçu quitte le cache d’images dès que la pièce est envoyée', (tester) async {
      await ouvrir(tester);
      await toucher(tester, LibellesKyc.prendrePhoto);
      final cle = await ApercuPieceIdentite.fournisseur(preparateur.piece).obtainKey(ImageConfiguration.empty);
      expect(imageCache.containsKey(cle), isTrue, reason: 'l’aperçu l’a bien mise en cache');

      await toucher(tester, LibellesKyc.envoyer);

      expect(imageCache.containsKey(cle), isFalse);
    });

    testWidgets('… et dès que la photo est retirée ou la page fermée', (tester) async {
      await ouvrir(tester);
      await toucher(tester, LibellesKyc.prendrePhoto);
      final premiere = preparateur.piece;
      final clePremiere = await ApercuPieceIdentite.fournisseur(premiere).obtainKey(ImageConfiguration.empty);

      preparateur.piece = pieceExemple(largeur: 6, hauteur: 5);
      await toucher(tester, LibellesKyc.reprendrePhoto);
      expect(imageCache.containsKey(clePremiere), isFalse, reason: 'remplacée par une autre photo');

      final cleSeconde = await ApercuPieceIdentite.fournisseur(preparateur.piece).obtainKey(ImageConfiguration.empty);
      expect(imageCache.containsKey(cleSeconde), isTrue);
      await tester.pumpWidget(const SizedBox());
      expect(imageCache.containsKey(cleSeconde), isFalse, reason: 'page fermée');
    });
  });

  group('accessibilité', () {
    for (final (nom, theme) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
      testWidgets('thème $nom : cibles tactiles et libellés, à chaque étape', (tester) async {
        final poignee = tester.ensureSemantics();
        depot.dossier = dossierRefuse();
        await ouvrir(tester, theme: theme);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

        await toucher(tester, LibellesKyc.prendrePhoto);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        poignee.dispose();
      });

      testWidgets('thème $nom : contrastes AA des textes, à chaque étape', (tester) async {
        final poignee = tester.ensureSemantics();
        final toleres = nom == 'clair' ? _defautsConnusPaletteClaire : const <String>{};
        depot.dossier = dossierRefuse();
        acquisition.erreur = const AccesCameraRefuse();
        await ouvrir(tester, theme: theme);
        expect((await libellesEnEchecDeContraste(tester)).difference(toleres), isEmpty, reason: 'refusée');

        await toucher(tester, LibellesKyc.prendrePhoto);
        expect((await libellesEnEchecDeContraste(tester)).difference(toleres), isEmpty, reason: 'accès refusé');

        acquisition.erreur = null;
        depot.erreurSoumission = const NetworkFailure();
        await toucher(tester, LibellesKyc.choisirGalerie);
        await toucher(tester, LibellesKyc.envoyer);
        expect((await libellesEnEchecDeContraste(tester)).difference(toleres), isEmpty, reason: 'échec d’envoi');
        poignee.dispose();
      });

      testWidgets('thème $nom : carte de statut et bandeaux peints avec les jetons AA (mesurés)', (tester) async {
        final statut = CouleursStatut.de(theme());
        depot.dossier = dossierRefuse(motif: 'Pièce expirée');
        acquisition.erreur = const PhotoIntrouvable();
        await ouvrir(tester, theme: theme);
        await toucher(tester, LibellesKyc.prendrePhoto);

        final description = LibellesKyc.descriptionStatut(dossierRefuse(), versHeureLocale: _utc);
        for (final texte in [
          'Pièce refusée',
          description,
          LibellesKyc.titreMotif,
          'Pièce expirée',
          LibellesKyc.echecPhoto(const PhotoIntrouvable()),
        ]) {
          final couleur = couleurDuTexte(tester, find.text(texte));
          expect(couleur, statut.contenuDanger, reason: texte);
          expect(contraste(couleur, statut.fondDanger), greaterThanOrEqualTo(4.5), reason: texte);
        }
      });
    }

    testWidgets('texte agrandi (× 2) : rien ne déborde, à chaque étape', (tester) async {
      depot.dossier = dossierRefuse();
      await ouvrir(tester, echelleTexte: 2, hauteur: 780);
      expect(tester.takeException(), isNull);

      await toucher(tester, LibellesKyc.prendrePhoto);
      depot.erreurSoumission = const NetworkFailure();
      await toucher(tester, LibellesKyc.envoyer);

      expect(tester.takeException(), isNull);
      await amener(tester, LibellesKyc.reessayerEnvoi);
      expect(find.text(LibellesKyc.reessayerEnvoi), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('« Retirer la photo » lisible (contenu, pas terracotta) dans les deux thèmes', (tester) async {
      for (final theme in [buildTheme, buildDarkTheme]) {
        await ouvrir(tester, theme: theme);
        await toucher(tester, LibellesKyc.prendrePhoto);
        final couleur = couleurDuTexte(tester, find.text(LibellesKyc.retirerPhoto));
        expect(couleur, theme().colorScheme.onSurface);
        await toucher(tester, LibellesKyc.retirerPhoto);
      }
    });
  });
}
