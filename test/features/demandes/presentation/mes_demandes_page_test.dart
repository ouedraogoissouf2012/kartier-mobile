import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/demandes/domain/entities/demande.dart';
import 'package:kartier_mobile/features/demandes/domain/repositories/demande_repository.dart';
import 'package:kartier_mobile/features/demandes/presentation/views/mes_demandes_page.dart';
import 'package:kartier_mobile/injection/injection.dart';

import '../../../helpers/erreurs_reseau.dart';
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
}
