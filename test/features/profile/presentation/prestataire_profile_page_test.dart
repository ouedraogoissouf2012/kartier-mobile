import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/hors_ligne/lecteur_avec_cache.dart';
import 'package:kartier_mobile/core/hors_ligne/lecture.dart';
import 'package:kartier_mobile/core/theme/couleurs_statut.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/ouverture_conversation_cubit.dart';
import 'package:kartier_mobile/features/profile/data/datasources/profile_remote_datasource.dart';
import 'package:kartier_mobile/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:kartier_mobile/features/profile/presentation/viewmodels/profile_cubit.dart';
import 'package:kartier_mobile/features/profile/presentation/views/prestataire_profile_page.dart';
import 'package:kartier_mobile/features/profile/presentation/widgets/barre_actions_profil.dart';
import 'package:kartier_mobile/features/profile/presentation/widgets/entete_profil.dart';
import 'package:kartier_mobile/features/trust_score/data/datasources/trust_score_remote_datasource.dart';
import 'package:kartier_mobile/features/trust_score/data/repositories/trust_score_repository_impl.dart';
import 'package:kartier_mobile/features/trust_score/presentation/viewmodels/trust_score_cubit.dart';
import 'package:kartier_mobile/features/trust_score/presentation/widgets/badge_trust_score.dart';
import 'package:kartier_mobile/features/trust_score/presentation/widgets/section_trust_score.dart';
import 'package:kartier_mobile/main.dart';

import '../../../helpers/accessibilite.dart';
import '../../../helpers/cache_lectures_memoire.dart';
import '../../../helpers/fake_http_client_adapter.dart';
import '../../chat/fakes/fake_ouverture_conversation.dart';
import '../../trust_score/fakes/fake_trust_score_repository.dart';
import '../../trust_score/fakes/reponses_backend_trust_score.dart';
import '../../trust_score/fakes/trust_scores_exemples.dart';
import '../fakes/fake_profile_repository.dart';
import '../fakes/reponses_backend_profil.dart';

void main() {
  late FakeProfileRepository depotProfil;
  late FakeTrustScoreRepository depotTrustScore;
  late FakeChatRepositoryOuverture depotChat;
  late ProfileCubit profil;
  late TrustScoreCubit trustScore;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() {
    depotProfil = FakeProfileRepository();
    depotTrustScore = FakeTrustScoreRepository();
    depotChat = FakeChatRepositoryOuverture();
    profil = ProfileCubit(depotProfil);
    trustScore = TrustScoreCubit(depotTrustScore);
  });

  tearDown(() async {
    await profil.close();
    await trustScore.close();
  });

  /// Monte l'application de test : un accueil, la page profil, et des écrans factices pour
  /// observer chaque navigation. Le profil public est ouvert par `push` depuis l'accueil (il a
  /// donc un retour) ; mon profil est la page d'accueil, comme dans l'onglet de HomePage.
  Future<GoRouter> monter(
    WidgetTester tester, {
    bool monProfil = false,
    ThemeData? theme,
    double echelleTexte = 1,
    double hauteur = 780,
    ProfileCubit? avecProfil,
    TrustScoreCubit? avecTrustScore,
    bool lectureRetenue = false,
    Widget? sectionCompte,
  }) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = Size(360 * 3, hauteur * 3);
    addTearDown(tester.view.reset);

    Widget page(String id, {required bool mien}) => MultiBlocProvider(
          providers: [
            BlocProvider<ProfileCubit>.value(value: avecProfil ?? profil),
            BlocProvider<TrustScoreCubit>.value(value: avecTrustScore ?? trustScore),
            // « Contacter » (#21) : fourni par la route du profil dans AppRouter.
            BlocProvider<OuvertureConversationCubit>(
              create: (context) {
                final routeur = GoRouter.of(context);
                return OuvertureConversationCubit(
                  depotChat,
                  afficher: (conversation) => routeur.push<void>('/chat/${conversation.id}'),
                );
              },
            ),
          ],
          child: PrestataireProfilePage(prestataireId: id, isOwnProfile: mien, sectionCompte: sectionCompte),
        );

    final routeur = GoRouter(
      initialLocation: monProfil ? '/moi' : '/accueil',
      routes: [
        GoRoute(path: '/accueil', builder: (_, __) => const Scaffold(body: Text('Écran accueil'))),
        GoRoute(path: '/moi', builder: (_, __) => page('p-1', mien: true)),
        GoRoute(path: '/profile/edit', builder: (_, __) => const Scaffold(body: Text('Écran modification'))),
        GoRoute(path: '/profile/:userId', builder: (_, etat) => page(etat.pathParameters['userId']!, mien: false)),
        GoRoute(
          path: '/chat/:conversationId',
          builder: (_, etat) => Scaffold(body: Text('Conversation ${etat.pathParameters['conversationId']}')),
        ),
        GoRoute(
          path: '/demandes/creer',
          builder: (_, etat) {
            final extra = etat.extra! as Map<String, dynamic>;
            return Scaffold(body: Text('Demande à ${extra['prestataireNom']} (${extra['prestataireId']})'));
          },
        ),
        GoRoute(path: '/demandes/recues', builder: (_, __) => const Scaffold(body: Text('Écran demandes reçues'))),
      ],
    );
    addTearDown(routeur.dispose);

    await tester.pumpWidget(MaterialApp.router(
      theme: theme ?? buildTheme(),
      routerConfig: routeur,
      builder: (context, enfant) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(echelleTexte)),
        child: enfant!,
      ),
    ));
    if (!monProfil) unawaited(routeur.push('/profile/p-1'));
    if (lectureRetenue) {
      // Un indicateur de progression tourne sans fin : laisser passer la transition seulement.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    } else {
      await tester.pumpAndSettle();
    }
    return routeur;
  }

  /// Fait défiler la page jusqu'à [cible].
  Future<void> allerA(WidgetTester tester, Finder cible) async {
    await tester.scrollUntilVisible(cible, 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
  }

  /// Bouton de type [T] portant [texte] : `find.byType` ne trouve pas les variantes `.icon`,
  /// sous-classes privées de FilledButton, OutlinedButton…
  Finder bouton<T extends Widget>(String texte) => find.ancestor(
        of: find.text(texte),
        matching: find.byWidgetPredicate((widget) => widget is T),
      );

  Finder dansEntete(String texte) =>
      find.descendant(of: find.byType(EnteteProfil), matching: find.text(texte));

  group('chargement', () {
    testWidgets('pendant la lecture : indicateur annoncé, ni contenu ni actions', (tester) async {
      final poignee = tester.ensureSemantics();
      depotProfil.lectureRetenue = Completer<void>();
      await monter(tester, lectureRetenue: true);

      expect(find.bySemanticsLabel('Chargement du profil'), findsOneWidget);
      expect(find.byType(EnteteProfil), findsNothing);
      expect(find.byType(BarreActionsProfil), findsNothing);

      depotProfil.lectureRetenue!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(EnteteProfil), findsOneWidget);
      poignee.dispose();
    });

    testWidgets('lit le profil public ET le Trust Score du prestataire affiché', (tester) async {
      await monter(tester);

      expect(depotProfil.profilsLus, ['p-1']);
      expect(depotProfil.nbLecturesMonProfil, 0);
      expect(depotTrustScore.appels, ['p-1']);
    });
  });

  group('profil complet', () {
    testWidgets('en-tête : nom, quartier, avis révélés, initiales et badge vérifié', (tester) async {
      await monter(tester);

      expect(dansEntete('Awa Koné'), findsOneWidget);
      expect(dansEntete('Cocody, Abidjan'), findsOneWidget);
      expect(dansEntete('4,3 · 4 avis'), findsOneWidget);
      expect(dansEntete('AK'), findsOneWidget);
      expect(dansEntete('Compte vérifié'), findsOneWidget);
    });

    testWidgets('ni email ni téléphone sur le profil public : le contact passe par Kartier',
        (tester) async {
      await monter(tester, hauteur: 3000);

      expect(find.textContaining('awa@example.com'), findsNothing);
      expect(find.textContaining('0700000000'), findsNothing);
    });

    testWidgets('Trust Score sous l’en-tête', (tester) async {
      await monter(tester, hauteur: 3000);

      expect(find.byType(SectionTrustScore), findsOneWidget);
      expect(find.text('85'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(SectionTrustScore)).dy,
        greaterThan(tester.getBottomLeft(find.byType(EnteteProfil)).dy - 1),
      );
    });

    testWidgets('services : titre, catégorie, tarif ou prix à discuter, indisponibilité dite',
        (tester) async {
      await monter(tester, hauteur: 3000);

      expect(find.text('Services proposés'), findsOneWidget);
      expect(find.text('Réparation de fuites'), findsOneWidget);
      expect(find.text('Plomberie'), findsOneWidget);
      expect(find.text('15000 FCFA/h'), findsOneWidget);
      expect(find.text('Soutien scolaire en maths'), findsOneWidget);
      expect(find.text('Cours particuliers'), findsOneWidget);
      expect(find.text('Prix à discuter'), findsOneWidget);
      expect(find.text('Indisponible pour le moment'), findsOneWidget);
    });

    testWidgets('avis révélés : auteur, date, note écrite, commentaire ; double aveugle expliqué',
        (tester) async {
      await monter(tester, hauteur: 3000);

      expect(find.text('Avis clients'), findsOneWidget);
      expect(
        find.text('Un avis n’est publié qu’une fois que le client et le prestataire se sont notés, '
            'ou à la fin du délai de notation.'),
        findsOneWidget,
      );
      expect(find.text('Yao Kouassi'), findsOneWidget);
      expect(find.text('20/12/2026'), findsOneWidget);
      expect(find.text('5/5'), findsOneWidget);
      expect(find.text('Travail soigné, ponctuelle.'), findsOneWidget);
      expect(find.text('Marie Bamba'), findsOneWidget);
      expect(find.text('4/5'), findsOneWidget);
    });

    testWidgets('chaque avis est lu d’un bloc, note dite « sur 5 », jamais « 5/5 »', (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester, hauteur: 3000);

      // La carte fusionne l'avis en un seul nœud : auteur, date, note, commentaire.
      expect(
        find.bySemanticsLabel('Yao Kouassi\n20/12/2026\nNote : 5 sur 5\nTravail soigné, ponctuelle.'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('5/5')), findsNothing);
      poignee.dispose();
    });

    testWidgets('plus de bouton « Évaluer » (route retirée côté serveur, notation : #34)',
        (tester) async {
      await monter(tester, hauteur: 3000);

      expect(find.byTooltip('Évaluer'), findsNothing);
      expect(find.textContaining('Évaluer'), findsNothing);
    });

    testWidgets('portfolio : aucune section inventée tant que le serveur ne fournit rien',
        (tester) async {
      await monter(tester, hauteur: 3000);

      expect(find.textContaining(RegExp('réalisation|portfolio', caseSensitive: false)), findsNothing);
    });
  });

  group('nouveau prestataire (ni avis, ni service, ni score)', () {
    testWidgets('états vides explicites, aucun score ni note inventés', (tester) async {
      depotProfil.profil = profilNouveau(id: 'p-1');
      depotTrustScore.reponse = trustScoreNonCalcule();
      await monter(tester, hauteur: 3000);

      expect(dansEntete('Ibrahim Diallo'), findsOneWidget);
      expect(dansEntete('Pas encore d’avis'), findsOneWidget);
      expect(find.byIcon(Icons.place_outlined), findsNothing, reason: 'pas de quartier');
      expect(find.text('—'), findsOneWidget);
      expect(find.text('Pas encore de score : il faut plus d’activité sur Kartier pour le calculer.'),
          findsOneWidget);
      expect(find.text('Aucun service proposé pour l’instant.'), findsOneWidget);
      expect(find.text('Aucun avis publié pour l’instant.'), findsOneWidget);
      expect(dansEntete('Compte vérifié'), findsNothing);
    });
  });

  group('badge « Compte vérifié »', () {
    testWidgets('absent tant que le Trust Score n’est pas lu', (tester) async {
      depotTrustScore.lectureRetenue = Completer<void>();
      await monter(tester, lectureRetenue: true);

      expect(dansEntete('Compte vérifié'), findsNothing);

      depotTrustScore.lectureRetenue!.complete();
      await tester.pumpAndSettle();
      expect(dansEntete('Compte vérifié'), findsOneWidget);
    });

    testWidgets('absent pour un compte non vérifié', (tester) async {
      depotTrustScore.reponse = trustScoreCalcule(verifie: false, score: 63);
      await monter(tester);

      expect(dansEntete('Compte vérifié'), findsNothing);
    });

    testWidgets('absent si le Trust Score est en échec : jamais affirmé sans preuve', (tester) async {
      depotTrustScore.erreur = const ServerFailure('Réponse HTTP 500');
      await monter(tester);

      expect(dansEntete('Compte vérifié'), findsNothing);
    });

    testWidgets('annoncé avec son sens aux lecteurs d’écran', (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester);

      expect(find.bySemanticsLabel('Compte vérifié par l’équipe Kartier'), findsOneWidget);
      poignee.dispose();
    });
  });

  group('badge du Trust Score (#10)', () {
    Finder badgeEntete() =>
        find.descendant(of: find.byType(EnteteProfil), matching: find.byType(BadgeTrustScore));

    testWidgets('en-tête : niveau et score du Trust Score lu', (tester) async {
      await monter(tester);

      expect(badgeEntete(), findsOneWidget);
      expect(dansEntete('Confiance élevée · 85/100'), findsOneWidget);
    });

    testWidgets('score moyen : son niveau', (tester) async {
      depotTrustScore.reponse = trustScoreCalcule(score: 63, verifie: false);
      await monter(tester);

      expect(dansEntete('Confiance moyenne · 63/100'), findsOneWidget);
    });

    testWidgets('nouveau prestataire : « Pas encore de score », ni 0 ni niveau', (tester) async {
      depotTrustScore.reponse = trustScoreNonCalcule();
      await monter(tester);

      expect(dansEntete('Pas encore de score'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(EnteteProfil), matching: find.textContaining('Confiance')),
        findsNothing,
      );
    });

    testWidgets('absent pendant la lecture du score, puis affiché', (tester) async {
      depotTrustScore.lectureRetenue = Completer<void>();
      await monter(tester, lectureRetenue: true);

      expect(badgeEntete(), findsNothing);

      depotTrustScore.lectureRetenue!.complete();
      await tester.pumpAndSettle();
      expect(dansEntete('Confiance élevée · 85/100'), findsOneWidget);
    });

    testWidgets('absent si le Trust Score est en échec : aucun niveau sans score', (tester) async {
      depotTrustScore.erreur = const NetworkFailure();
      await monter(tester);

      expect(badgeEntete(), findsNothing);
    });

    testWidgets('annoncé aux lecteurs d’écran : score sur 100, puis niveau', (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester);

      expect(find.bySemanticsLabel('Score de confiance : 85 sur 100, confiance élevée'), findsOneWidget);
      poignee.dispose();
    });

    testWidgets('repères de lecture des niveaux dans la carte « Score de confiance »', (tester) async {
      await monter(tester, hauteur: 3000);

      expect(
        find.descendant(
          of: find.byType(SectionTrustScore),
          matching: find.text('Lecture du score : confiance faible en dessous de 40, moyenne de 40 à 70, '
              'élevée au-delà de 70.'),
        ),
        findsOneWidget,
      );
    });
  });

  group('échecs', () {
    testWidgets('hors ligne : message clair, « Réessayer » relit profil ET Trust Score', (tester) async {
      depotProfil.erreurLecture = const NetworkFailure();
      depotTrustScore.erreur = const NetworkFailure();
      await monter(tester);

      expect(find.text('Pas de connexion internet'), findsOneWidget);
      expect(find.text('Vérifiez votre connexion, puis réessayez.'), findsOneWidget);
      expect(find.byType(BarreActionsProfil), findsNothing);

      depotProfil.erreurLecture = null;
      depotTrustScore.erreur = null;
      await tester.tap(bouton<FilledButton>('Réessayer'));
      await tester.pumpAndSettle();

      expect(depotProfil.profilsLus, ['p-1', 'p-1']);
      expect(depotTrustScore.appels, ['p-1', 'p-1']);
      expect(dansEntete('Awa Koné'), findsOneWidget);
      expect(find.byType(BarreActionsProfil), findsOneWidget);
    });

    testWidgets('« Réessayer » ne relit pas un Trust Score déjà obtenu', (tester) async {
      depotProfil.erreurLecture = const NetworkFailure();
      await monter(tester);

      depotProfil.erreurLecture = null;
      await tester.tap(bouton<FilledButton>('Réessayer'));
      await tester.pumpAndSettle();

      expect(depotTrustScore.appels, ['p-1']);
    });

    testWidgets('profil introuvable (404) : dit, sans proposer de réessayer', (tester) async {
      depotProfil.erreurLecture = const NotFoundFailure('absent');
      await monter(tester);

      expect(find.text('Profil introuvable'), findsOneWidget);
      expect(find.text('Ce profil n’existe pas ou n’est plus disponible.'), findsOneWidget);
      expect(find.text('Réessayer'), findsNothing);
    });

    testWidgets('erreur serveur : message générique et « Réessayer », jamais le texte technique',
        (tester) async {
      depotProfil.erreurLecture = const ServerFailure('Réponse HTTP 500');
      await monter(tester);

      expect(find.text('Profil indisponible'), findsOneWidget);
      expect(find.text('Le profil n’a pas pu être chargé. Réessayez dans un instant.'), findsOneWidget);
      expect(find.text('Réessayer'), findsOneWidget);
      expect(find.textContaining('HTTP'), findsNothing);
    });

    testWidgets('l’échec est annoncé dès son apparition (région dynamique)', (tester) async {
      final poignee = tester.ensureSemantics();
      depotProfil.erreurLecture = const NetworkFailure();
      await monter(tester);

      expect(
        tester.getSemantics(find.text('Pas de connexion internet')),
        containsSemantics(isLiveRegion: true),
      );
      poignee.dispose();
    });

    testWidgets('en échec, le retour reste possible', (tester) async {
      depotProfil.erreurLecture = const NetworkFailure();
      await monter(tester);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.text('Écran accueil'), findsOneWidget);
    });

    testWidgets('Trust Score en échec, profil lu : le profil s’affiche, la carte dit l’échec',
        (tester) async {
      depotTrustScore.erreur = const NetworkFailure();
      await monter(tester, hauteur: 3000);

      expect(dansEntete('Awa Koné'), findsOneWidget);
      expect(find.text('Score de confiance indisponible hors connexion.'), findsOneWidget);
      expect(find.byType(BarreActionsProfil), findsOneWidget);
    });
  });

  group('actions (profil public)', () {
    testWidgets('« Contacter » est l’action principale : bouton plein, en premier', (tester) async {
      await monter(tester);

      final contacter = bouton<FilledButton>('Contacter');
      final demander = bouton<OutlinedButton>('Faire une demande');
      expect(contacter, findsOneWidget);
      expect(demander, findsOneWidget);
      expect(tester.getTopLeft(contacter).dy, lessThan(tester.getTopLeft(demander).dy));
      expect(tester.getSize(contacter).width, tester.getSize(demander).width);
    });

    testWidgets('« Contacter » ouvre la conversation que le serveur rend pour ce prestataire (#21)', (tester) async {
      await monter(tester);

      await tester.tap(find.text('Contacter'));
      await tester.pumpAndSettle();

      expect(depotChat.ouvertures, [(prestataireId: 'p-1', demandeId: null)]);
      expect(find.text('Conversation $idConversationOuverte'), findsOneWidget);
    });

    testWidgets('« Faire une demande » ouvre la création, prestataire désigné', (tester) async {
      await monter(tester);

      await tester.tap(find.text('Faire une demande'));
      await tester.pumpAndSettle();

      expect(find.text('Demande à Awa Koné (p-1)'), findsOneWidget);
    });

    testWidgets('les actions restent visibles en bas pendant le défilement', (tester) async {
      await monter(tester);

      await allerA(tester, find.text('Marie Bamba'));

      expect(find.text('Contacter').hitTestable(), findsOneWidget);
    });
  });

  group('mon profil (onglet du prestataire)', () {
    testWidgets('lit MON profil et mes statistiques, et mon Trust Score', (tester) async {
      await monter(tester, monProfil: true);

      expect(depotProfil.nbLecturesMonProfil, 1);
      expect(depotProfil.profilsLus, isEmpty);
      expect(depotTrustScore.appels, ['p-1']);
    });

    testWidgets('statistiques affichées ; ni « Contacter » ni barre d’application', (tester) async {
      await monter(tester, monProfil: true, hauteur: 3000);

      expect(find.text('Mes statistiques'), findsOneWidget);
      for (final (libelle, valeur) in [
        ('Demandes', '12'),
        ('Acceptées', '3'),
        ('Terminées', '7'),
        ('Refusées', '2'),
        ('Taux d’acceptation', '83 %'),
      ]) {
        expect(find.text(libelle), findsOneWidget, reason: libelle);
        expect(find.text(valeur), findsOneWidget, reason: valeur);
      }
      expect(find.text('Contacter'), findsNothing);
      expect(find.byType(AppBar), findsNothing);
    });

    testWidgets('« Modifier mon profil » ouvre la modification', (tester) async {
      await monter(tester, monProfil: true);

      await tester.tap(find.byTooltip('Modifier mon profil'));
      await tester.pumpAndSettle();

      expect(find.text('Écran modification'), findsOneWidget);
    });

    testWidgets('« Demandes reçues » ouvre la liste des demandes', (tester) async {
      await monter(tester, monProfil: true);

      await tester.tap(find.text('Demandes reçues'));
      await tester.pumpAndSettle();

      expect(find.text('Écran demandes reçues'), findsOneWidget);
    });

    testWidgets('« Réessayer » relit mon profil, pas un profil public', (tester) async {
      depotProfil.erreurLecture = const NetworkFailure();
      await monter(tester, monProfil: true);

      depotProfil.erreurLecture = null;
      await tester.tap(bouton<FilledButton>('Réessayer'));
      await tester.pumpAndSettle();

      expect(depotProfil.nbLecturesMonProfil, 2);
      expect(depotProfil.profilsLus, isEmpty);
    });

    testWidgets('section du compte (vérification d’identité, #12) : sous le Trust Score, avant les statistiques',
        (tester) async {
      await monter(tester, monProfil: true, hauteur: 3000, sectionCompte: const Text('Section du compte'));

      expect(find.text('Section du compte'), findsOneWidget);
      final y = tester.getTopLeft(find.text('Section du compte')).dy;
      expect(y, greaterThan(tester.getBottomLeft(find.byType(SectionTrustScore)).dy));
      expect(y, lessThan(tester.getTopLeft(find.text('Mes statistiques')).dy));
    });

    testWidgets('hors ligne (#15) : mon profil depuis sa copie, sous l’indicateur ; « Actualiser » relit',
        (tester) async {
      depotProfil.provenanceProfil =
          DuCache(enregistreLe: DateTime(2026, 12, 25, 18, 30), cause: CauseIndisponibilite.horsLigne);
      await monter(tester, monProfil: true);

      expect(find.text('Hors ligne · données du 25/12/2026 à 18:30'), findsOneWidget);
      expect(dansEntete('Awa Koné'), findsOneWidget);

      depotProfil.provenanceProfil = const DuServeur();
      await tester.tap(find.text('Actualiser'));
      await tester.pumpAndSettle();

      expect(depotProfil.nbLecturesMonProfil, 2);
      expect(find.textContaining('Hors ligne'), findsNothing);
    });

    testWidgets('données du serveur : aucun indicateur hors ligne', (tester) async {
      await monter(tester, monProfil: true);

      expect(find.textContaining('Hors ligne'), findsNothing);
    });

    testWidgets('section du compte ignorée sur un profil public, même fournie', (tester) async {
      await monter(tester, hauteur: 3000, sectionCompte: const Text('Section du compte'));

      expect(find.text('Section du compte'), findsNothing);
      expect(find.byType(SectionTrustScore), findsOneWidget);
    });
  });

  group('pile réelle (Dio, datasources, repositories ; seul le réseau est simulé)', () {
    late FakeHttpClientAdapter adaptateur;
    late ProfileCubit profilReel;
    late TrustScoreCubit trustScoreReel;

    setUp(() {
      adaptateur = FakeHttpClientAdapter();
      final dio = dioDeTest(adaptateur);
      profilReel = ProfileCubit(
        ProfileRepositoryImpl(ProfileRemoteDatasource(dio), lecteur: LecteurAvecCache(CacheLecturesMemoire())),
      );
      trustScoreReel = TrustScoreCubit(TrustScoreRepositoryImpl(TrustScoreRemoteDatasource(dio)));
    });

    tearDown(() async {
      await profilReel.close();
      await trustScoreReel.close();
    });

    testWidgets('corps du backend : profil, score, badge, services et avis', (tester) async {
      adaptateur
        ..repondre('GET', '/users/p-1/profile', corps: profilPrestataireBackend(id: 'p-1'))
        ..repondre('GET', '/prestataires/p-1/trust-score',
            corps: trustScoreCalculeBackend(prestataireId: 'p-1'));
      await monter(tester, hauteur: 3000, avecProfil: profilReel, avecTrustScore: trustScoreReel);

      expect(dansEntete('Awa Koné'), findsOneWidget);
      expect(dansEntete('4,3 · 4 avis'), findsOneWidget);
      expect(dansEntete('Compte vérifié'), findsOneWidget);
      expect(find.text('85'), findsOneWidget);
      expect(find.text('Réparation de fuites'), findsOneWidget);
      expect(find.text('Fatou Traoré'), findsOneWidget);
    });

    testWidgets('identifiant inconnu (500 du backend) et compte non prestataire (404) : '
        'message générique, jamais le texte du serveur', (tester) async {
      adaptateur
        ..repondre('GET', '/users/p-1/profile', statut: 500, corps: erreurInterneBackend)
        ..repondre('GET', '/prestataires/p-1/trust-score', statut: 404, corps: trustScoreIntrouvableBackend);
      await monter(tester, avecProfil: profilReel, avecTrustScore: trustScoreReel);

      expect(find.text('Profil indisponible'), findsOneWidget);
      expect(find.textContaining('Une erreur interne'), findsNothing);
      expect(find.textContaining('DioException'), findsNothing);
    });

    testWidgets('hors ligne : message réseau ; le retour du réseau rétablit tout', (tester) async {
      adaptateur
        ..couperReseau('GET', '/users/p-1/profile')
        ..couperReseau('GET', '/prestataires/p-1/trust-score');
      await monter(tester, avecProfil: profilReel, avecTrustScore: trustScoreReel);
      expect(find.text('Pas de connexion internet'), findsOneWidget);

      adaptateur
        ..repondre('GET', '/users/p-1/profile', corps: profilPrestataireBackend(id: 'p-1'))
        ..repondre('GET', '/prestataires/p-1/trust-score',
            corps: trustScoreNonCalculeBackend(prestataireId: 'p-1'));
      await tester.tap(bouton<FilledButton>('Réessayer'));
      await tester.pumpAndSettle();

      expect(dansEntete('Awa Koné'), findsOneWidget);
      await allerA(tester, find.text('—'));
      expect(find.text('—'), findsOneWidget);
    });
  });

  group('thème et accessibilité', () {
    /// Couleurs du dégradé de l'en-tête.
    List<Color> degradeEntete(WidgetTester tester) => tester
        .widgetList<DecoratedBox>(
          find.descendant(of: find.byType(EnteteProfil), matching: find.byType(DecoratedBox)),
        )
        .map((boite) => boite.decoration)
        .whereType<BoxDecoration>()
        .map((decoration) => decoration.gradient)
        .whereType<LinearGradient>()
        .single
        .colors;

    for (final (nom, fabriqueTheme) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
      testWidgets('thème $nom : dégradé de l’en-tête issu des jetons', (tester) async {
        final theme = fabriqueTheme();
        await monter(tester, theme: theme);

        expect(degradeEntete(tester),
            [theme.colorScheme.primaryContainer, theme.colorScheme.secondaryContainer]);
      });

      testWidgets('thème $nom : textes de l’en-tête lisibles (≥ 4,5:1) sur tout le dégradé, '
          'pastilles lisibles sur leur fond', (tester) async {
        final theme = fabriqueTheme();
        await monter(tester, theme: theme);

        for (final texte in ['Awa Koné', 'Cocody, Abidjan']) {
          final couleur = couleurDuTexte(tester, dansEntete(texte));
          for (final teinte in degradeEntete(tester)) {
            expect(contraste(couleur, teinte), greaterThanOrEqualTo(4.5), reason: '« $texte » sur $teinte');
          }
        }
        // Pastilles et initiales de l'avatar sont posées sur `surface`.
        final fondPastille = theme.colorScheme.surface;
        for (final texte in ['4,3 · 4 avis', 'Compte vérifié', 'AK']) {
          expect(contraste(couleurDuTexte(tester, dansEntete(texte)), fondPastille),
              greaterThanOrEqualTo(4.5), reason: texte);
        }
        final iconeBadge = tester.widget<Icon>(
          find.descendant(of: find.byType(BadgeCompteVerifie), matching: find.byIcon(Icons.verified_rounded)),
        );
        expect(contraste(iconeBadge.color!, fondPastille), greaterThanOrEqualTo(3), reason: 'icône du badge');
        // Le badge du Trust Score a son propre fond, celui du statut de son niveau.
        final badge = find.descendant(of: find.byType(EnteteProfil), matching: find.byType(BadgeTrustScore));
        final fondBadge = (tester
                .widget<DecoratedBox>(find.descendant(of: badge, matching: find.byType(DecoratedBox)))
                .decoration as BoxDecoration)
            .color!;
        expect(fondBadge, CouleursStatut.de(theme).fondSucces, reason: 'score 85 : confiance élevée');
        expect(
          contraste(couleurDuTexte(tester, dansEntete('Confiance élevée · 85/100')), fondBadge),
          greaterThanOrEqualTo(4.5),
          reason: 'texte du badge du Trust Score',
        );
      });

      testWidgets('thème $nom : cibles tactiles ≥ 48 dp et toutes libellées (profil public)',
          (tester) async {
        final poignee = tester.ensureSemantics();
        await monter(tester, theme: fabriqueTheme(), hauteur: 3000);

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        poignee.dispose();
      });

      testWidgets('thème $nom : cibles tactiles ≥ 48 dp et toutes libellées (mon profil, échec)',
          (tester) async {
        final poignee = tester.ensureSemantics();
        await monter(tester, theme: fabriqueTheme(), monProfil: true, hauteur: 3000);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

        depotProfil.erreurLecture = const NetworkFailure();
        await profil.loadMyProfile();
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        poignee.dispose();
      });
    }

    testWidgets('thème clair : contraste du texte (WCAG AA), hors défauts connus du design system',
        (tester) async {
      // Défauts de la palette claire, propres aux composants du thème et suivis par #43 :
      // titre blanc de l'AppBar et texte blanc des boutons pleins sur `primary` #E07B39
      // (2,97:1), texte `primary` des boutons contour sur fond clair (≈ 2,8:1). Ce test échoue
      // si la page ajoute un autre défaut.
      const defautsConnusDuDesignSystem = {
        'Profil prestataire',
        'Contacter',
        'Faire une demande',
        'Demandes reçues',
        'Réessayer',
      };
      final poignee = tester.ensureSemantics();
      await monter(tester, hauteur: 3000);
      expect(await libellesEnEchecDeContraste(tester), everyElement(isIn(defautsConnusDuDesignSystem)));

      depotProfil.erreurLecture = const NetworkFailure();
      await profil.loadProfile('p-1');
      await tester.pumpAndSettle();
      expect(await libellesEnEchecDeContraste(tester), everyElement(isIn(defautsConnusDuDesignSystem)));
      poignee.dispose();
    });

    testWidgets('thème clair, mon profil : contraste du texte hors défauts connus', (tester) async {
      const defautsConnusDuDesignSystem = {'Demandes reçues'};
      final poignee = tester.ensureSemantics();
      await monter(tester, monProfil: true, hauteur: 3000);

      expect(await libellesEnEchecDeContraste(tester), everyElement(isIn(defautsConnusDuDesignSystem)));
      poignee.dispose();
    });

    testWidgets('thème sombre : contraste du texte de toute la page (WCAG AA)', (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester, theme: buildDarkTheme(), hauteur: 3000);
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      depotProfil.erreurLecture = const NetworkFailure();
      await profil.loadProfile('p-1');
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      poignee.dispose();
    });

    testWidgets('thème sombre, mon profil : contraste du texte (WCAG AA)', (tester) async {
      final poignee = tester.ensureSemantics();
      await monter(tester, theme: buildDarkTheme(), monProfil: true, hauteur: 3000);

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      poignee.dispose();
    });

    for (final monProfil in [false, true]) {
      testWidgets('texte agrandi (× 2) sur petit écran, ${monProfil ? 'mon profil' : 'profil public'} : '
          'aucun débordement, chargé ou en échec', (tester) async {
        await monter(tester, monProfil: monProfil, echelleTexte: 2);
        expect(tester.takeException(), isNull);
        await allerA(tester, find.text('Marie Bamba'));
        expect(tester.takeException(), isNull);

        depotProfil.erreurLecture = const NetworkFailure();
        monProfil ? await profil.loadMyProfile() : await profil.loadProfile('p-1');
        await tester.pumpAndSettle();
        expect(find.text('Pas de connexion internet'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('photo de profil injoignable : les initiales restent, aucune erreur', (tester) async {
      depotProfil.profil = profilDeTest(id: 'p-1', photoUrl: 'https://images.kartier.test/awa.jpg');
      await monter(tester);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(dansEntete('AK'), findsOneWidget);
    });
  });
}
