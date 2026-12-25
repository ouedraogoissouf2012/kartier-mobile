import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kartier_mobile/features/demandes/domain/repositories/demande_repository.dart';
import 'package:kartier_mobile/features/demandes/presentation/views/create_demande_page.dart';
import 'package:kartier_mobile/features/services/domain/entities/service_offert.dart';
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

  /// Ouvre le formulaire depuis un écran précédent, comme le fait l'application,
  /// pour pouvoir observer le retour (`context.pop()`) après l'envoi.
  Future<void> ouvrirFormulaire(WidgetTester tester) async {
    final routeur = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/demandes/creer'),
              child: const Text('Écran précédent'),
            ),
          ),
        ),
        GoRoute(
          path: '/demandes/creer',
          builder: (_, __) => const CreateDemandePage(
            prestataireId: 'u-presta-1',
            prestataireNom: 'Awa Koné',
            categorieInitiale: CategorieService.electricite,
          ),
        ),
      ],
    );
    addTearDown(routeur.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: routeur));
    await tester.tap(find.text('Écran précédent'));
    await tester.pumpAndSettle();
  }

  Finder champ(String libelle) => find.widgetWithText(TextFormField, libelle);

  Future<void> envoyer(WidgetTester tester) async {
    final bouton = find.text('Envoyer la demande');
    await tester.ensureVisible(bouton);
    await tester.tap(bouton);
    await tester.pump();
  }

  testWidgets('affiche le prestataire choisi et la catégorie pré-sélectionnée', (tester) async {
    await ouvrirFormulaire(tester);

    expect(find.text('Demande à Awa Koné'), findsOneWidget);
    expect(find.text('Electricité'), findsOneWidget);
  });

  testWidgets('titre trop court : erreur de validation et rien n’est envoyé', (tester) async {
    await ouvrirFormulaire(tester);
    await tester.enterText(champ('Titre de la demande'), ' ab ');

    await envoyer(tester);

    expect(find.text('Titre trop court'), findsOneWidget);
    expect(depot.creations, isEmpty);
  });

  testWidgets('demande valide : champs nettoyés (vides → absents), confirmation puis retour',
      (tester) async {
    await ouvrirFormulaire(tester);
    await tester.enterText(champ('Titre de la demande'), '  Prise qui ne marche plus ');
    await tester.enterText(champ('Description (optionnel)'), '   ');
    await tester.enterText(champ('Adresse d\'intervention (optionnel)'), ' Cocody, rue 12 ');

    await envoyer(tester);
    await tester.pump();

    expect(depot.creations, [
      (
        prestataireId: 'u-presta-1',
        categorie: CategorieService.electricite,
        titre: 'Prise qui ne marche plus',
        description: null,
        adresse: 'Cocody, rue 12',
      ),
    ]);
    expect(find.text('Demande envoyée avec succès'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Écran précédent'), findsOneWidget);
    expect(find.byType(CreateDemandePage), findsNothing);
  });

  testWidgets('échec de l’envoi : message d’erreur, le formulaire reste ouvert et réutilisable',
      (tester) async {
    depot.erreurCreation = erreurHorsLigne();
    await ouvrirFormulaire(tester);
    await tester.enterText(champ('Titre de la demande'), 'Prise qui ne marche plus');

    await envoyer(tester);
    await tester.pump();

    expect(find.text('Erreur lors de l\'envoi de la demande'), findsOneWidget);
    expect(find.byType(CreateDemandePage), findsOneWidget);
    final bouton = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Envoyer la demande'),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    expect(bouton.onPressed, isNotNull, reason: 'l’utilisateur doit pouvoir réessayer');
  });
}
