import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/services/domain/entities/service_offert.dart';
import 'package:kartier_mobile/features/services/domain/services/localisation_appareil.dart';
import 'package:kartier_mobile/features/services/domain/usecases/search_services_usecase.dart';
import 'package:kartier_mobile/features/services/presentation/pertinence/badge_meilleure_correspondance.dart';
import 'package:kartier_mobile/features/services/presentation/pertinence/bouton_pertinence.dart';
import 'package:kartier_mobile/features/services/presentation/pertinence/legende_classement.dart';
import 'package:kartier_mobile/features/services/presentation/viewmodels/search_cubit.dart';
import 'package:kartier_mobile/features/services/presentation/views/search_page.dart';
import 'package:kartier_mobile/features/services/presentation/widgets/service_card.dart';
import 'package:kartier_mobile/main.dart';

import '../../../helpers/accessibilite.dart';
import '../fakes/fake_localisation_appareil.dart';
import '../fakes/fake_service_repository.dart';
import '../fakes/pertinences_exemples.dart';

const _delai = Timeout(Duration(seconds: 60));

/// Résultats dont l'ordre (celui du serveur) n'est ni celui des scores ni celui des distances.
final _a = serviceTrouve('a', titre: 'Service A', pertinence: pertinenceNote, distanceKm: 1.25);
final _b = serviceTrouve('b', titre: 'Service B', pertinence: pertinenceNouveau, distanceKm: 0.5);
final _c = serviceTrouve('c', titre: 'Service C', pertinence: pertinenceNote, distanceKm: 3);
final _d = serviceTrouve('d', titre: 'Service D', distanceKm: 2);
final _e = serviceTrouve('e', titre: 'Service E', pertinence: pertinenceNouveau, distanceKm: 4);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late FakeServiceRepository depot;
  late FakeLocalisationAppareil localisation;

  setUp(() {
    depot = FakeServiceRepository();
    localisation = FakeLocalisationAppareil();
  });

  /// Monte la page (qui lance la recherche à l'ouverture) sur un écran haut : toutes les cartes
  /// sont construites.
  Future<void> ouvrirPage(WidgetTester tester, {ThemeData? theme}) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(400 * 3, 3200 * 3);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? buildTheme(),
        home: BlocProvider(
          create: (_) => SearchCubit(SearchServicesUseCase(depot), localisation),
          child: const SearchPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder carte(String id) => find.byWidgetPredicate((w) => w is ServiceCard && w.service.id == id);

  /// Identifiants des cartes, de haut en bas.
  List<String> ordreAffiche(WidgetTester tester) {
    final cartes = tester.widgetList<ServiceCard>(find.byType(ServiceCard)).toList()
      ..sort((x, y) => tester.getTopLeft(find.byWidget(x)).dy.compareTo(tester.getTopLeft(find.byWidget(y)).dy));
    return [for (final c in cartes) c.service.id];
  }

  /// Identifiants des cartes portant le badge « Meilleure correspondance ».
  List<String> distinguees(WidgetTester tester, List<String> ids) => [
        for (final id in ids)
          if (find.descendant(of: carte(id), matching: find.byType(BadgeMeilleureCorrespondance)).evaluate().isNotEmpty)
            id,
      ];

  group('liste des résultats : l’ordre du serveur, les trois premiers distingués', () {
    testWidgets('ordre affiché = ordre reçu (ni par score, ni par distance)', (tester) async {
      depot.repondre([_a, _b, _c, _d, _e]);

      await ouvrirPage(tester);

      expect(ordreAffiche(tester), ['a', 'b', 'c', 'd', 'e']);
      expect(tester.widget<ServiceCard>(carte('a')).rang, 1);
      expect(tester.widget<ServiceCard>(carte('e')).rang, 5);
    }, timeout: _delai);

    testWidgets('« Meilleure correspondance » sur les rangs 1 à 3 seulement', (tester) async {
      depot.repondre([_a, _b, _c, _e]);

      await ouvrirPage(tester);

      expect(distinguees(tester, ['a', 'b', 'c', 'e']), ['a', 'b', 'c']);
      expect(find.byType(BadgeMeilleureCorrespondance), findsNWidgets(3));
    }, timeout: _delai);

    testWidgets('un résultat sans pertinence parmi les trois premiers : il garde son rang, sans badge ; '
        'le quatrième n’en hérite pas', (tester) async {
      depot.repondre([_a, _d, _b, _c]);

      await ouvrirPage(tester);

      expect(ordreAffiche(tester), ['a', 'd', 'b', 'c']);
      expect(distinguees(tester, ['a', 'd', 'b', 'c']), ['a', 'b']);
      // Le serveur a bien classé par pertinence : la légende reste, même si un résultat est illisible.
      expect(find.byType(LegendeClassement), findsOneWidget);
    }, timeout: _delai);

    testWidgets('moins de trois résultats : chacun est distingué', (tester) async {
      depot.repondre([_b, _a]);

      await ouvrirPage(tester);

      expect(distinguees(tester, ['b', 'a']), ['b', 'a']);
    }, timeout: _delai);

    testWidgets('chaque résultat avec pertinence a son bouton ; pas les autres', (tester) async {
      depot.repondre([_a, _d, _b]);

      await ouvrirPage(tester);

      expect(find.byType(BoutonPertinence), findsNWidgets(2));
      expect(find.descendant(of: carte('d'), matching: find.byType(BoutonPertinence)), findsNothing);
    }, timeout: _delai);

    testWidgets('l’explication ouverte est celle du résultat touché', (tester) async {
      depot.repondre([_a, _b]);
      await ouvrirPage(tester);

      await tester.tap(find.descendant(of: carte('b'), matching: find.byType(BoutonPertinence)));
      await tester.pumpAndSettle();

      expect(find.text('Pertinence : 64 / 100'), findsOneWidget);
      expect(find.text('500 m (rayon de 5 km)'), findsOneWidget);
    }, timeout: _delai);
  });

  group('légende du classement', () {
    testWidgets('en tête de la liste, avant le premier résultat', (tester) async {
      depot.repondre([_a, _b]);

      await ouvrirPage(tester);

      expect(find.byType(LegendeClassement), findsOneWidget);
      expect(find.text('Classés du plus pertinent au moins pertinent'), findsOneWidget);
      expect(
        tester.getBottomLeft(find.byType(LegendeClassement)).dy,
        lessThan(tester.getTopLeft(carte('a')).dy),
      );
    }, timeout: _delai);

    testWidgets('serveur d’avant #13 (aucune pertinence) : pas de légende, ni badge, ni bouton', (tester) async {
      depot.repondre([_d, serviceTrouve('f', titre: 'Service F')]);

      await ouvrirPage(tester);

      expect(ordreAffiche(tester), ['d', 'f']);
      expect(find.byType(LegendeClassement), findsNothing);
      expect(find.byType(BadgeMeilleureCorrespondance), findsNothing);
      expect(find.byType(BoutonPertinence), findsNothing);
    }, timeout: _delai);

    for (final (nom, fabrique) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
      testWidgets('thème $nom : légende lisible sur le fond de la page (≥ 4,5:1)', (tester) async {
        final theme = fabrique();
        depot.repondre([_a]);

        await ouvrirPage(tester, theme: theme);

        final texte = couleurDuTexte(tester, find.text('Classés du plus pertinent au moins pertinent'));
        expect(contraste(texte, theme.scaffoldBackgroundColor), greaterThanOrEqualTo(4.5));
      }, timeout: _delai);
    }
  });

  group('nouvelle recherche', () {
    testWidgets('filtre par catégorie : le nouvel ordre du serveur, les badges suivent les nouveaux rangs',
        (tester) async {
      depot
        ..repondre([_a, _b, _c, _e])
        ..repondre([_e, _c, _b, _a]);
      await ouvrirPage(tester);

      // Deuxième puce de la barre (visible sans défilement horizontal).
      await tester.tap(find.widgetWithText(FilterChip, 'Plomberie'));
      await tester.pumpAndSettle();

      expect(depot.recherches.last.categorie, CategorieService.plomberie);
      expect(ordreAffiche(tester), ['e', 'c', 'b', 'a']);
      expect(distinguees(tester, ['e', 'c', 'b', 'a']), ['e', 'c', 'b']);
    }, timeout: _delai);

    testWidgets('position impossible : le message, et « Réessayer » relance la recherche', (tester) async {
      localisation.echouer(const EchecLocalisation(MotifEchecLocalisation.permissionRefusee));
      depot.repondre([_a]);

      await ouvrirPage(tester);
      expect(find.text('Impossible de récupérer votre position'), findsOneWidget);
      expect(depot.recherches, isEmpty);

      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      expect(ordreAffiche(tester), ['a']);
    }, timeout: _delai);

    testWidgets('échec de la recherche : le message d’échec', (tester) async {
      depot.echouer(const NetworkFailure());

      await ouvrirPage(tester);

      expect(find.text('Erreur lors de la recherche'), findsOneWidget);
      expect(find.byType(ServiceCard), findsNothing);
    }, timeout: _delai);

    testWidgets('aucun résultat : l’état vide, sans légende', (tester) async {
      depot.repondre([]);

      await ouvrirPage(tester);

      expect(find.text('Aucun prestataire dans votre zone'), findsOneWidget);
      expect(find.byType(LegendeClassement), findsNothing);
    }, timeout: _delai);
  });
}
