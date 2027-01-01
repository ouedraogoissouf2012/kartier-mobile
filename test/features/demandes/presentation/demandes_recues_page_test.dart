import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/hors_ligne/lecture.dart';
import 'package:kartier_mobile/features/demandes/domain/entities/demande.dart';
import 'package:kartier_mobile/features/demandes/domain/repositories/demande_repository.dart';
import 'package:kartier_mobile/features/demandes/presentation/views/demandes_recues_page.dart';
import 'package:kartier_mobile/features/revue/domain/entities/revue_demande.dart';
import 'package:kartier_mobile/features/revue/domain/repositories/revue_repository.dart';
import 'package:kartier_mobile/features/revue/presentation/views/feuille_revue.dart';
import 'package:kartier_mobile/injection/injection.dart';

import '../../../helpers/erreurs_reseau.dart';
import '../../revue/fakes/fake_revue_repository.dart';
import '../../revue/fakes/revues_exemples.dart';
import '../fakes/fake_demande_repository.dart';

// La page lit le repository via get_it (pas encore de cubit pour les demandes,
// cf. #29) : le substitut est enregistré dans le conteneur réel le temps du test.

void main() {
  late FakeDemandeRepository depot;

  late FakeRevueRepository revues;

  setUp(() {
    depot = FakeDemandeRepository();
    getIt.registerSingleton<DemandeRepository>(depot);
    revues = FakeRevueRepository(revue: revueANoter(role: RoleRevue.prestataire));
    getIt.registerSingleton<RevueRepository>(revues);
  });

  tearDown(() => getIt.reset());

  Future<void> monterPage(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: DemandesRecuesPage()));
    await tester.pump();
  }

  Future<void> toucher(WidgetTester tester, String action) async {
    await tester.tap(find.text(action));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('affiche les demandes reçues avec le client, l’adresse et la description',
      (tester) async {
    depot.demandesRecues = [
      demandeDeTest('dem-1', adresse: 'Cocody, rue des Jardins', description: 'Le robinet goutte'),
    ];

    await monterPage(tester);

    expect(depot.nbLecturesRecues, 1);
    expect(find.text('Fuite sous l’évier'), findsOneWidget);
    expect(find.text('Client : Yao Kouassi'), findsOneWidget);
    expect(find.text('Cocody, rue des Jardins'), findsOneWidget);
    expect(find.text('Le robinet goutte'), findsOneWidget);
  });

  testWidgets('aucune demande reçue : message dédié', (tester) async {
    await monterPage(tester);

    expect(find.text('Aucune demande reçue'), findsOneWidget);
  });

  testWidgets('échec du chargement : un message d’erreur remplace la liste', (tester) async {
    depot.erreurLecture = erreurHttp(403, chemin: '/demandes/recues');

    await monterPage(tester);

    expect(find.textContaining('Erreur'), findsOneWidget);
    expect(find.byType(Card), findsNothing);
  });

  testWidgets('accès refusé : le motif simple, sans statut HTTP ni nom d’exception', (tester) async {
    depot.erreurLecture = const ForbiddenFailure();

    await monterPage(tester);

    expect(find.text('Erreur : Accès refusé'), findsOneWidget);
  });

  testWidgets('hors ligne (#15) : la copie, sous l’indicateur ; actions toujours visibles', (tester) async {
    depot
      ..demandesRecues = [demandeDeTest('dem-1')]
      ..provenance = DuCache(enregistreLe: DateTime(2026, 12, 25, 18, 30), cause: CauseIndisponibilite.horsLigne);

    await monterPage(tester);

    expect(find.text('Hors ligne · données du 25/12/2026 à 18:30'), findsOneWidget);
    expect(find.text('Fuite sous l’évier'), findsOneWidget);
    expect(find.text('Accepter'), findsOneWidget);
  });

  testWidgets('hors ligne (#15) : « Actualiser » relit la liste', (tester) async {
    depot.provenance = DuCache(enregistreLe: DateTime(2026, 12, 25, 18, 30), cause: CauseIndisponibilite.horsLigne);
    await monterPage(tester);

    await tester.tap(find.text('Actualiser'));
    await tester.pump();

    expect(depot.nbLecturesRecues, 2);
  });

  testWidgets('demande ouverte : « Accepter » la passe à EN_COURS et propose de la terminer',
      (tester) async {
    depot.demandesRecues = [demandeDeTest('dem-1')];
    await monterPage(tester);

    await toucher(tester, 'Accepter');

    expect(depot.misesAJour, [(demandeId: 'dem-1', statut: StatutDemande.enCours)]);
    expect(depot.nbLecturesRecues, 2);
    expect(find.text('En cours'), findsOneWidget);
    expect(find.text('Marquer terminée'), findsOneWidget);
    expect(find.text('Accepter'), findsNothing);
  });

  testWidgets('demande ouverte : « Refuser » la passe à ANNULEE', (tester) async {
    depot.demandesRecues = [demandeDeTest('dem-1')];
    await monterPage(tester);

    await toucher(tester, 'Refuser');

    expect(depot.misesAJour, [(demandeId: 'dem-1', statut: StatutDemande.annulee)]);
    expect(find.text('Annulée'), findsOneWidget);
  });

  testWidgets('demande en cours : « Marquer terminée » la passe à TERMINEE', (tester) async {
    depot.demandesRecues = [demandeDeTest('dem-1', statut: StatutDemande.enCours)];
    await monterPage(tester);

    expect(find.text('Accepter'), findsNothing);
    expect(find.text('Refuser'), findsNothing);

    await toucher(tester, 'Marquer terminée');

    expect(depot.misesAJour, [(demandeId: 'dem-1', statut: StatutDemande.terminee)]);
    expect(find.text('Terminée'), findsOneWidget);
    // Prestation terminée : l'évaluation est aussitôt proposée.
    expect(find.text('Évaluation'), findsOneWidget);
  });

  testWidgets('demande terminée : seule « Évaluation » est proposée ; annulée : aucune action', (tester) async {
    depot.demandesRecues = [
      demandeDeTest('dem-1', titre: 'Terminée 1', statut: StatutDemande.terminee),
      demandeDeTest('dem-2', titre: 'Annulée 2', statut: StatutDemande.annulee),
    ];

    await monterPage(tester);

    expect(find.text('Terminée'), findsOneWidget);
    expect(find.text('Annulée'), findsOneWidget);
    for (final action in ['Accepter', 'Refuser', 'Marquer terminée']) {
      expect(find.text(action), findsNothing, reason: action);
    }
    final carteTerminee = find.ancestor(of: find.text('Terminée 1'), matching: find.byType(Card));
    final carteAnnulee = find.ancestor(of: find.text('Annulée 2'), matching: find.byType(Card));
    final bouton = find.byWidgetPredicate((w) => w is ButtonStyleButton);
    expect(find.descendant(of: carteTerminee, matching: bouton), findsOneWidget);
    expect(find.descendant(of: carteTerminee, matching: find.text('Évaluation')), findsOneWidget);
    expect(find.descendant(of: carteAnnulee, matching: bouton), findsNothing);
  });

  testWidgets('« Évaluation » ouvre la feuille de CETTE demande : le prestataire note son client',
      (tester) async {
    depot.demandesRecues = [
      demandeDeTest('dem-7', titre: 'Poser une étagère', statut: StatutDemande.terminee),
    ];
    await monterPage(tester);

    await tester.tap(find.text('Évaluation'));
    await tester.pumpAndSettle();

    expect(find.byType(FeuilleRevue), findsOneWidget);
    expect(revues.consultations, ['dem-7']);
    expect(find.descendant(of: find.byType(FeuilleRevue), matching: find.text('Poser une étagère')), findsOneWidget);
    expect(find.text('Prestation avec Yao Kouassi'), findsOneWidget);
    expect(find.text('Notez votre client'), findsOneWidget);
  });

  testWidgets('transition refusée par le backend : message d’erreur et statut inchangé',
      (tester) async {
    depot
      ..demandesRecues = [demandeDeTest('dem-1')]
      ..erreurMiseAJour = erreurHttp(409, chemin: '/demandes/dem-1/statut');
    await monterPage(tester);

    await toucher(tester, 'Accepter');

    expect(find.text('Erreur lors de la mise à jour'), findsOneWidget);
    expect(find.text('Ouverte'), findsOneWidget);
    expect(depot.nbLecturesRecues, 1);
  });
}
