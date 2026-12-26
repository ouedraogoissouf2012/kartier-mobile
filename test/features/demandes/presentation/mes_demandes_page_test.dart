import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/hors_ligne/lecture.dart';
import 'package:kartier_mobile/features/demandes/domain/entities/demande.dart';
import 'package:kartier_mobile/features/demandes/domain/repositories/demande_repository.dart';
import 'package:kartier_mobile/features/demandes/presentation/views/mes_demandes_page.dart';
import 'package:kartier_mobile/features/revue/domain/repositories/revue_repository.dart';
import 'package:kartier_mobile/features/revue/presentation/views/feuille_revue.dart';
import 'package:kartier_mobile/injection/injection.dart';

import '../../../helpers/erreurs_reseau.dart';
import '../../revue/fakes/fake_revue_repository.dart';
import '../fakes/fake_demande_repository.dart';

// La page lit le repository via get_it (pas encore de cubit pour les demandes,
// cf. #29) : le substitut est enregistré dans le conteneur réel le temps du test.

void main() {
  late FakeDemandeRepository depot;

  setUp(() {
    depot = FakeDemandeRepository();
    getIt.registerSingleton<DemandeRepository>(depot);
  });

  tearDown(() => getIt.reset());

  Future<void> monterPage(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: MesDemandesPage()));
    await tester.pump();
  }

  testWidgets('affiche les demandes du client avec leur statut et le prestataire', (tester) async {
    depot.mesDemandes = [
      demandeDeTest('dem-1'),
      demandeDeTest('dem-2', titre: 'Peindre le salon', statut: StatutDemande.enCours),
    ];

    await monterPage(tester);

    expect(depot.nbLecturesMesDemandes, 1);
    expect(find.text('Fuite sous l’évier'), findsOneWidget);
    expect(find.text('Peindre le salon'), findsOneWidget);
    expect(find.text('Ouverte'), findsOneWidget);
    expect(find.text('En cours'), findsOneWidget);
    expect(find.text('Awa Koné'), findsNWidgets(2));
  });

  testWidgets('aucune demande : message dédié', (tester) async {
    await monterPage(tester);

    expect(find.text('Aucune demande pour le moment'), findsOneWidget);
  });

  testWidgets('échec du chargement : un message d’erreur remplace la liste', (tester) async {
    depot.erreurLecture = erreurHorsLigne();

    await monterPage(tester);

    expect(find.textContaining('Erreur'), findsOneWidget);
    expect(find.byType(Card), findsNothing);
  });

  group('hors ligne (#15)', () {
    testWidgets('copie locale : la liste, sous l’indicateur « Hors ligne · données du … »', (tester) async {
      depot
        ..mesDemandes = [demandeDeTest('dem-1')]
        ..provenance = DuCache(enregistreLe: DateTime(2026, 12, 25, 18, 30), cause: CauseIndisponibilite.horsLigne);

      await monterPage(tester);

      expect(find.text('Hors ligne · données du 25/12/2026 à 18:30'), findsOneWidget);
      expect(find.text('Fuite sous l’évier'), findsOneWidget);
    });

    testWidgets('« Actualiser » relit ; données du serveur : l’indicateur disparaît', (tester) async {
      depot.provenance = DuCache(enregistreLe: DateTime(2026, 12, 25, 18, 30), cause: CauseIndisponibilite.horsLigne);
      await monterPage(tester);
      depot.provenance = const DuServeur();

      await tester.tap(find.text('Actualiser'));
      await tester.pump();

      expect(depot.nbLecturesMesDemandes, 2);
      expect(find.textContaining('Hors ligne'), findsNothing);
    });

    testWidgets('données du serveur : aucun indicateur', (tester) async {
      depot.mesDemandes = [demandeDeTest('dem-1')];

      await monterPage(tester);

      expect(find.textContaining('Hors ligne'), findsNothing);
    });

    testWidgets('hors ligne sans copie : le dit simplement, sans détail technique', (tester) async {
      depot.erreurLecture = const NetworkFailure();

      await monterPage(tester);

      expect(find.text('Erreur : pas de connexion, et aucune demande enregistrée sur l’appareil'), findsOneWidget);
      expect(find.textContaining('Failure'), findsNothing);
    });
  });

  testWidgets('seule une demande ouverte peut être annulée par le client', (tester) async {
    depot.mesDemandes = [
      demandeDeTest('dem-1', statut: StatutDemande.enCours),
      demandeDeTest('dem-2', statut: StatutDemande.terminee),
      demandeDeTest('dem-3', statut: StatutDemande.annulee),
    ];

    await monterPage(tester);

    expect(find.text('Annuler'), findsNothing);
  });

  testWidgets('« Annuler » passe la demande à ANNULEE puis recharge la liste', (tester) async {
    depot.mesDemandes = [demandeDeTest('dem-1')];
    await monterPage(tester);

    await tester.tap(find.text('Annuler'));
    await tester.pump();
    await tester.pump();

    expect(depot.misesAJour, [(demandeId: 'dem-1', statut: StatutDemande.annulee)]);
    expect(depot.nbLecturesMesDemandes, 2);
    expect(find.text('Annulée'), findsOneWidget);
    expect(find.text('Annuler'), findsNothing);
  });

  testWidgets('échec de l’annulation : message d’erreur et statut inchangé', (tester) async {
    depot
      ..mesDemandes = [demandeDeTest('dem-1')]
      ..erreurMiseAJour = erreurHttp(409, chemin: '/demandes/dem-1/statut');
    await monterPage(tester);

    await tester.tap(find.text('Annuler'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Erreur lors de la mise à jour'), findsOneWidget);
    expect(find.text('Ouverte'), findsOneWidget);
    expect(depot.nbLecturesMesDemandes, 1);
  });

  group('évaluation d’une demande terminée (revue en double aveugle, #11)', () {
    late FakeRevueRepository revues;

    setUp(() {
      revues = FakeRevueRepository();
      getIt.registerSingleton<RevueRepository>(revues);
    });

    testWidgets('seule une demande terminée propose « Évaluation »', (tester) async {
      depot.mesDemandes = [
        demandeDeTest('dem-1', titre: 'Ouverte 1'),
        demandeDeTest('dem-2', titre: 'En cours 2', statut: StatutDemande.enCours),
        demandeDeTest('dem-3', titre: 'Terminée 3', statut: StatutDemande.terminee),
        demandeDeTest('dem-4', titre: 'Annulée 4', statut: StatutDemande.annulee),
      ];

      await monterPage(tester);

      expect(find.text('Évaluation'), findsOneWidget);
      final carteTerminee = find.ancestor(of: find.text('Terminée 3'), matching: find.byType(Card));
      expect(find.descendant(of: carteTerminee, matching: find.text('Évaluation')), findsOneWidget);
      expect(revues.consultations, isEmpty, reason: 'aucune lecture de revue avant d’ouvrir la feuille');
    });

    testWidgets('« Évaluation » ouvre la feuille de CETTE demande : le client note son prestataire',
        (tester) async {
      depot.mesDemandes = [demandeDeTest('dem-3', titre: 'Réparer la porte', statut: StatutDemande.terminee)];
      await monterPage(tester);

      await tester.tap(find.text('Évaluation'));
      await tester.pumpAndSettle();

      expect(find.byType(FeuilleRevue), findsOneWidget);
      expect(revues.consultations, ['dem-3']);
      expect(find.descendant(of: find.byType(FeuilleRevue), matching: find.text('Réparer la porte')), findsOneWidget);
      expect(find.text('Prestation avec Awa Koné'), findsOneWidget);
      expect(find.text('Notez votre prestataire'), findsOneWidget);
    });
  });
}
