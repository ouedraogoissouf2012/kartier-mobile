import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/constants/app_constants.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/statut_kyc.dart';
import 'package:kartier_mobile/features/kyc/presentation/libelles_kyc.dart';
import 'package:kartier_mobile/features/kyc/presentation/viewmodels/apercu_kyc_cubit.dart';
import 'package:kartier_mobile/features/kyc/presentation/widgets/tuile_verification_identite.dart';
import 'package:kartier_mobile/main.dart';

import '../../../helpers/accessibilite.dart';
import '../fakes/dossiers_kyc_exemples.dart';
import '../fakes/fakes_kyc.dart';

void main() {
  late FakeKycRepository depot;
  late ApercuKycCubit apercu;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() {
    depot = FakeKycRepository();
    apercu = ApercuKycCubit(depot);
  });

  tearDown(() => apercu.close());

  /// Un profil factice qui porte la tuile, et une page de vérification factice qui change le
  /// dossier (comme un envoi) avant qu'on en revienne.
  Future<GoRouter> monter(WidgetTester tester, {ThemeData Function()? theme}) async {
    final routeur = GoRouter(
      initialLocation: '/profil',
      routes: [
        GoRoute(
          path: '/profil',
          builder: (_, __) => Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: BlocProvider.value(value: apercu, child: const TuileVerificationIdentite()),
            ),
          ),
        ),
        GoRoute(
          path: AppConstants.verificationIdentiteRoute,
          builder: (_, __) => const Scaffold(body: Text('Page de vérification')),
        ),
      ],
    );
    addTearDown(routeur.dispose);
    await tester.pumpWidget(MaterialApp.router(theme: (theme ?? buildTheme)(), routerConfig: routeur));
    await tester.pumpAndSettle();
    return routeur;
  }

  testWidgets('chargement : titre et attente', (tester) async {
    depot.consultationRetenue = Completer<void>();
    unawaited(apercu.charger());

    await monter(tester);

    expect(find.text(LibellesKyc.titrePage), findsOneWidget);
    expect(find.text('Chargement du statut…'), findsOneWidget);
    depot.consultationRetenue!.complete();
    await tester.pumpAndSettle();
  });

  for (final (dossier, resume) in [
    (dossierNonSoumis, 'À faire : envoyez votre pièce d’identité'),
    (dossierEnAttente(), 'En cours d’examen'),
    (dossierValide(), 'Identité vérifiée'),
    (dossierRefuse(), 'Pièce refusée : envoyez-en une autre'),
  ]) {
    testWidgets('${dossier.statut} : « $resume »', (tester) async {
      depot.dossier = dossier;
      await apercu.charger();

      await monter(tester);

      expect(find.text(resume), findsOneWidget);
    });
  }

  testWidgets('statut illisible : indisponible, la tuile reste un accès à la page', (tester) async {
    depot.erreurConsultation = const NetworkFailure();
    await apercu.charger();

    await monter(tester);

    expect(find.text('Statut indisponible pour l’instant'), findsOneWidget);
    await tester.tap(find.byType(TuileVerificationIdentite));
    await tester.pumpAndSettle();
    expect(find.text('Page de vérification'), findsOneWidget);
  });

  testWidgets('toucher la tuile ouvre la page ; au retour, le statut est relu', (tester) async {
    await apercu.charger();
    final routeur = await monter(tester);

    await tester.tap(find.byType(TuileVerificationIdentite));
    await tester.pumpAndSettle();
    expect(find.text('Page de vérification'), findsOneWidget);
    depot.dossier = dossierEnAttente();
    routeur.pop();
    await tester.pumpAndSettle();

    expect(depot.consultations, 2);
    expect(apercu.state, const ApercuKycCharge(StatutKyc.enAttente));
    expect(find.text('En cours d’examen'), findsOneWidget);
  });

  testWidgets('lecteur d’écran : une seule cible, titre et statut lus ensemble', (tester) async {
    final poignee = tester.ensureSemantics();
    depot.dossier = dossierRefuse();
    await apercu.charger();
    await monter(tester);

    expect(
      tester.getSemantics(find.byType(ListTile)),
      containsSemantics(
        label: '${LibellesKyc.titrePage}\nPièce refusée : envoyez-en une autre',
        hasTapAction: true,
      ),
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    poignee.dispose();
  });

  for (final (nom, theme) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
    testWidgets('thème $nom : contrastes AA', (tester) async {
      final poignee = tester.ensureSemantics();
      await apercu.charger();
      await monter(tester, theme: theme);

      expect(await libellesEnEchecDeContraste(tester), isEmpty);
      poignee.dispose();
    });
  }
}
