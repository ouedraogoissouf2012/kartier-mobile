import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/theme/couleurs_statut.dart';
import 'package:kartier_mobile/features/chat/domain/entities/echec_enregistrement.dart';
import 'package:kartier_mobile/features/chat/domain/services/lecteur_audio.dart';
import 'package:kartier_mobile/features/chat/presentation/libelles_vocal.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/chat_cubit.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/enregistrement_vocal_cubit.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/lecture_vocale_cubit.dart';
import 'package:kartier_mobile/features/chat/presentation/views/chat_page.dart';
import 'package:kartier_mobile/features/chat/presentation/widgets/lecteur_vocal.dart';
import 'package:kartier_mobile/features/chat/presentation/widgets/message_bubble.dart';
import 'package:kartier_mobile/features/chat/presentation/widgets/onde_sonore.dart';
import 'package:kartier_mobile/features/chat/presentation/widgets/zone_saisie_chat.dart';
import 'package:kartier_mobile/main.dart';

import '../../../helpers/accessibilite.dart';
import '../../kyc/fakes/fakes_kyc.dart' show FakeReglagesApplication;
import '../fakes/envois_exemples.dart';
import '../fakes/fake_chat_repository.dart';
import '../fakes/fakes_vocal.dart';
import 'montage_chat_page.dart';

const _cheminEnregistrement = '/cache/messages-vocaux/enregistrements/enr-1.m4a';

/// `testWidgets` borné à 2 minutes : un blocage échoue vite au lieu d'occuper le poste 10 minutes.
void testerPage(String description, WidgetTesterCallback corps) =>
    testWidgets(description, corps, timeout: const Timeout(Duration(minutes: 2)));

void main() {
  late FakeChatRepository depotChat;
  late FakeEnregistreurVocal micro;
  late FakeMessageVocalRepository depotVocal;
  late FakeMinuteur minuteur;
  late FakeReglagesApplication reglages;
  late FakeLecteurAudio lecteur;
  late FakeFichiersVocaux fichiers;
  late ChatCubit chat;
  late EnregistrementVocalCubit enregistrement;
  late LectureVocaleCubit lecture;
  var cubitsCrees = false;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() {
    depotChat = FakeChatRepository()..historique = [messageDeTest('m1', contenu: 'Bonjour')];
    micro = FakeEnregistreurVocal();
    depotVocal = FakeMessageVocalRepository();
    minuteur = FakeMinuteur();
    reglages = FakeReglagesApplication();
    lecteur = FakeLecteurAudio();
    fichiers = FakeFichiersVocaux();
    cubitsCrees = false;
  });

  /// Les cubits naissent dans le corps du test (zone du temps simulé de `testWidgets`) : créés dans
  /// `setUp`, leurs abonnements et leurs suites s'exécuteraient hors de ce temps et la page attendrait
  /// indéfiniment.
  void creerCubits() {
    chat = ChatCubit(repository: depotChat, conversationId: 'conv-1', currentUserId: 'u-client-1');
    enregistrement = EnregistrementVocalCubit(
      conversationId: 'conv-1',
      enregistreur: micro,
      depot: depotVocal,
      minuteur: minuteur,
      reglages: reglages,
    );
    lecture = LectureVocaleCubit(lecteur: lecteur, depot: depotVocal, fichiers: fichiers);
    cubitsCrees = true;
  }

  tearDown(() async {
    if (!cubitsCrees) return;
    await chat.close();
    await enregistrement.close();
    await lecture.close();
  });

  Future<void> ouvrir(WidgetTester tester, {ThemeData Function()? theme, double largeur = 360}) async {
    creerCubits();
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = Size(largeur * 3, 800 * 3);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ecranDeConversation(
      chat: chat,
      enregistrement: enregistrement,
      lecture: lecture,
      theme: (theme ?? buildTheme)(),
    ));
    await tester.pumpAndSettle();
  }

  /// Démarre un enregistrement par le micro de la zone de saisie.
  Future<void> enregistrer(WidgetTester tester) async {
    await tester.tap(find.byTooltip(LibellesVocal.enregistrer));
    await tester.pumpAndSettle();
  }

  Future<void> enregistrerPuisArreter(WidgetTester tester, {Duration ecoule = const Duration(seconds: 12)}) async {
    await enregistrer(tester);
    minuteur.dernier.ecoule = ecoule;
    await tester.tap(find.byTooltip(LibellesVocal.arreterEnregistrement));
    await tester.pumpAndSettle();
  }

  group('zone de saisie', () {
    testerPage('champ vide : le micro ; texte saisi : le bouton d’envoi', (tester) async {
      await ouvrir(tester);

      expect(find.byTooltip(LibellesVocal.enregistrer), findsOneWidget);
      expect(find.byTooltip(LibellesVocal.envoyerTexte), findsNothing);

      await tester.enterText(find.byType(TextField), 'À demain');
      await tester.pump();

      expect(find.byTooltip(LibellesVocal.envoyerTexte), findsOneWidget);
      expect(find.byTooltip(LibellesVocal.enregistrer), findsNothing);

      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      expect(find.byTooltip(LibellesVocal.enregistrer), findsOneWidget);
    });

    testerPage('envoi d’un message texte inchangé', (tester) async {
      await ouvrir(tester);

      await tester.enterText(find.byType(TextField), '  À demain  ');
      await tester.pump();
      await tester.tap(find.byTooltip(LibellesVocal.envoyerTexte));
      await tester.pumpAndSettle();

      expect(depotChat.envois, [(conversationId: 'conv-1', contenu: 'À demain')]);
      // Depuis la file d'envoi hors ligne (#15), le texte s'affiche quand la file annonce son dépôt :
      // on annonce exactement le texte déposé.
      depotChat.publierFile([envoiDeTest('a', contenu: depotChat.envois.single.contenu)]);
      await tester.pumpAndSettle();
      expect(find.text('À demain'), findsOneWidget);
      expect(find.byTooltip(LibellesVocal.enregistrer), findsOneWidget);
    });

    testerPage('message texte en route : ni envoi ni micro, un indicateur', (tester) async {
      depotChat.envoiRetenu = Completer<void>();
      await ouvrir(tester);

      await tester.enterText(find.byType(TextField), 'Bonjour');
      await tester.pump();
      await tester.tap(find.byTooltip(LibellesVocal.envoyerTexte));
      await tester.pump();

      expect(find.byTooltip(LibellesVocal.enregistrer), findsNothing);
      expect(find.byTooltip(LibellesVocal.envoyerTexte), findsNothing);
      depotChat.envoiRetenu!.complete();
      await tester.pumpAndSettle();
    });
  });

  group('enregistrement', () {
    testerPage('micro : chronomètre sur 1:00 et onde ; le temps avance', (tester) async {
      await ouvrir(tester);

      await enregistrer(tester);

      expect(micro.demarrages, 1);
      expect(find.text('0:00 / 1:00'), findsOneWidget);
      expect(find.byType(OndeSonore), findsOneWidget);
      expect(find.byType(TextField), findsNothing);

      minuteur.dernier.tic(const Duration(milliseconds: 5100));
      await tester.pumpAndSettle();

      expect(find.text('0:05 / 1:00'), findsOneWidget);
      expect(find.bySemanticsLabel('Enregistrement en cours, 5 sur 60 secondes'), findsOneWidget);
    });

    testerPage('annuler : retour à la saisie, rien n’est gardé', (tester) async {
      await ouvrir(tester);
      await enregistrer(tester);

      await tester.tap(find.byTooltip(LibellesVocal.annulerEnregistrement));
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsOneWidget);
      expect(micro.effaces, [_cheminEnregistrement]);
    });

    testerPage('arrêter : aperçu avec sa durée, écoute, suppression et envoi proposés', (tester) async {
      await ouvrir(tester);

      await enregistrerPuisArreter(tester);

      expect(find.byType(LecteurVocal), findsOneWidget);
      expect(find.text('0:12'), findsOneWidget);
      expect(find.byTooltip(LibellesVocal.ecouter), findsOneWidget);
      expect(find.byTooltip(LibellesVocal.supprimerEnregistrement), findsOneWidget);
      expect(find.byTooltip(LibellesVocal.envoyer), findsOneWidget);
    });

    testerPage('60 s atteintes : arrêt automatique annoncé', (tester) async {
      await ouvrir(tester);
      await enregistrer(tester);

      minuteur.dernier.tic(const Duration(seconds: 60));
      await tester.pumpAndSettle();

      expect(find.text(LibellesVocal.dureeMaxAtteinte), findsOneWidget);
      expect(find.text('1:00'), findsOneWidget);
    });

    testerPage('écouter l’aperçu : le fichier local est joué', (tester) async {
      await ouvrir(tester);
      await enregistrerPuisArreter(tester);

      await tester.tap(find.byTooltip(LibellesVocal.ecouter));
      await tester.pumpAndSettle();

      expect(lecteur.commandes, ['ouvrir $_cheminEnregistrement', 'lire']);
      expect(find.byTooltip(LibellesVocal.mettreEnPause), findsOneWidget);
    });

    testerPage('supprimer l’aperçu : retour à la saisie, fichier effacé', (tester) async {
      await ouvrir(tester);
      await enregistrerPuisArreter(tester);

      await tester.tap(find.byTooltip(LibellesVocal.supprimerEnregistrement));
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsOneWidget);
      expect(micro.effaces, [_cheminEnregistrement]);
    });
  });

  group('envoi', () {
    testerPage('progression, puis message vocal dans la conversation et retour à la saisie', (tester) async {
      depotVocal.envoiRetenu = Completer<void>();
      await ouvrir(tester);
      await enregistrerPuisArreter(tester);

      await tester.tap(find.byTooltip(LibellesVocal.envoyer));
      await tester.pump();

      expect(find.text('Envoi du message vocal… 100 %'), findsOneWidget);
      final barre = tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
      expect(barre.value, 1.0);
      expect(find.byTooltip(LibellesVocal.supprimerEnregistrement), findsOneWidget);
      expect(
        tester.widget<IconButton>(find.ancestor(
            of: find.byIcon(Icons.delete_outline_rounded), matching: find.byType(IconButton))).onPressed,
        isNull,
        reason: 'pas de suppression pendant l’envoi',
      );

      depotVocal.envoiRetenu!.complete();
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsOneWidget);
      final etat = chat.state as ChatLoaded;
      expect(etat.messages.map((m) => m.id), ['m1', 'm-vocal']);
      expect(find.byType(LecteurVocal), findsOneWidget, reason: 'la bulle du message vocal envoyé');
      expect(micro.effaces, [_cheminEnregistrement]);
    });

    testerPage('refus du serveur (413) : son motif, seule la suppression est proposée', (tester) async {
      depotVocal.erreurEnvoi = const PayloadTooLargeFailure('Le message vocal dépasse la taille maximale de 2 Mo');
      await ouvrir(tester);
      await enregistrerPuisArreter(tester);

      await tester.tap(find.byTooltip(LibellesVocal.envoyer));
      await tester.pumpAndSettle();

      expect(
        find.text('Le message vocal dépasse la taille maximale de 2 Mo Supprimez-le et enregistrez-en un plus court.'),
        findsOneWidget,
      );
      expect(find.byTooltip(LibellesVocal.envoyer), findsNothing);
      expect(find.byTooltip(LibellesVocal.reessayerEnvoi), findsNothing);
      expect(find.byTooltip(LibellesVocal.supprimerEnregistrement), findsOneWidget);
    });

    testerPage('hors ligne : explication et nouvelle tentative proposée', (tester) async {
      depotVocal.erreurEnvoi = const NetworkFailure();
      await ouvrir(tester);
      await enregistrerPuisArreter(tester);

      await tester.tap(find.byTooltip(LibellesVocal.envoyer));
      await tester.pumpAndSettle();

      expect(find.text(LibellesVocal.echecEnvoi(const EchecEnvoiVocal(CauseEchecEnvoiVocal.horsLigne))), findsOneWidget);
      depotVocal.erreurEnvoi = null;
      await tester.tap(find.byTooltip(LibellesVocal.reessayerEnvoi));
      await tester.pumpAndSettle();

      expect((chat.state as ChatLoaded).messages.last.id, 'm-vocal');
    });
  });

  group('micro refusé', () {
    testerPage('explication, réglages proposés, puis fermeture de l’explication', (tester) async {
      micro.autorisation = false;
      await ouvrir(tester);

      await enregistrer(tester);

      expect(find.text(LibellesVocal.echecEnregistrement(const AccesMicroRefuse())), findsOneWidget);
      await tester.tap(find.text(LibellesVocal.ouvrirReglages));
      await tester.pumpAndSettle();
      expect(reglages.ouvertures, 1);

      await tester.tap(find.byTooltip(LibellesVocal.fermer));
      await tester.pumpAndSettle();
      expect(find.text(LibellesVocal.echecEnregistrement(const AccesMicroRefuse())), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
    });

    testerPage('réglages qui ne s’ouvrent pas : le chemin à suivre est indiqué', (tester) async {
      micro.autorisation = false;
      reglages.resultat = false;
      await ouvrir(tester);
      await enregistrer(tester);

      await tester.tap(find.text(LibellesVocal.ouvrirReglages));
      await tester.pumpAndSettle();

      expect(find.text(LibellesVocal.reglagesIndisponibles), findsOneWidget);
    });

    testerPage('micro indisponible : explication sans réglages', (tester) async {
      micro.erreurDemarrage = microIndisponible;
      await ouvrir(tester);

      await enregistrer(tester);

      expect(find.text(LibellesVocal.echecEnregistrement(const MicroIndisponible())), findsOneWidget);
      expect(find.text(LibellesVocal.ouvrirReglages), findsNothing);
    });
  });

  group('messages vocaux de la conversation', () {
    setUp(() => depotChat.historique = [messageDeTest('m1'), messageVocalDeTest('m2')]);

    testerPage('bulle : durée, puis lecture et pause', (tester) async {
      await ouvrir(tester);

      expect(find.text('0:12'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Message vocal de 12 secondes')), findsOneWidget);

      await tester.tap(find.byTooltip(LibellesVocal.ecouter));
      await tester.pumpAndSettle();

      expect(depotVocal.lectures.single.chemin, '/api/v1/messages/audio/m2');
      expect(lecteur.commandes.last, 'lire');
      lecteur.emettre(const EtatLecteur(enLecture: true, position: Duration(seconds: 3)));
      await tester.pumpAndSettle();
      expect(find.text('0:03'), findsOneWidget);
      expect(tester.widget<Slider>(find.byType(Slider)).value, 3000);

      await tester.tap(find.byTooltip(LibellesVocal.mettreEnPause));
      await tester.pumpAndSettle();
      expect(lecteur.commandes.last, 'pause');
      expect(find.byTooltip(LibellesVocal.ecouter), findsOneWidget);
    });

    testerPage('message indisponible (403) : explication sous la bulle', (tester) async {
      depotVocal.erreurLecture = const ForbiddenFailure();
      await ouvrir(tester);

      await tester.tap(find.byTooltip(LibellesVocal.ecouter));
      await tester.pumpAndSettle();

      expect(find.text(LibellesVocal.echecLecture(EchecLecture.indisponible)), findsOneWidget);
    });

    testerPage('un seul son : démarrer un enregistrement arrête le message en cours', (tester) async {
      await ouvrir(tester);
      await tester.tap(find.byTooltip(LibellesVocal.ecouter));
      await tester.pumpAndSettle();

      await enregistrer(tester);

      expect(lecture.state, const EtatLectureVocale());
      expect(lecteur.commandes.last, 'arreter');
    });

    testerPage('aperçu en cours d’écoute puis envoyé : l’écoute s’arrête', (tester) async {
      await ouvrir(tester);
      await enregistrerPuisArreter(tester);
      await tester.tap(find.byTooltip(LibellesVocal.ecouter).last);
      await tester.pumpAndSettle();
      expect(lecture.state.cle, 'fichier:$_cheminEnregistrement');

      await tester.tap(find.byTooltip(LibellesVocal.envoyer));
      await tester.pumpAndSettle();

      expect(lecture.state.cle, isNull);
    });

    testerPage('écoute d’un message pendant l’aperçu : l’aperçu supprimé ne l’interrompt pas', (tester) async {
      await ouvrir(tester);
      await enregistrerPuisArreter(tester);
      await tester.tap(find.byTooltip(LibellesVocal.ecouter).first);
      await tester.pumpAndSettle();
      expect(lecture.state.cle, 'message:m2');

      await tester.tap(find.byTooltip(LibellesVocal.supprimerEnregistrement));
      await tester.pumpAndSettle();

      expect(lecture.state.cle, 'message:m2');
      expect(lecture.state.phase, PhaseLecture.lecture);
    });
  });

  group('application masquée', () {
    void masquer(WidgetTester tester) {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    }

    testerPage('pendant l’enregistrement : il s’arrête et reste à écouter et envoyer', (tester) async {
      await ouvrir(tester);
      await enregistrer(tester);
      minuteur.dernier.ecoule = const Duration(seconds: 8);

      masquer(tester);
      await tester.pump();

      expect(enregistrement.state, isA<EnregistrementPret>());
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byTooltip(LibellesVocal.envoyer), findsOneWidget);
    });

    testerPage('pendant l’écoute : pause', (tester) async {
      depotChat.historique = [messageVocalDeTest('m2')];
      await ouvrir(tester);
      await tester.tap(find.byTooltip(LibellesVocal.ecouter));
      await tester.pumpAndSettle();

      masquer(tester);
      await tester.pump();

      expect(lecture.state.phase, PhaseLecture.pause);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });
  });

  group('accessibilité', () {
    for (final (nom, theme) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
      // Écran de la conversation avec une bulle vocale, pendant l'enregistrement puis l'aperçu (le champ
      // texte existant, qui n'est pas affiché alors, n'est pas l'objet de ces contrôles).
      testerPage('thème $nom : cibles tactiles et libellés, enregistrement puis aperçu', (tester) async {
        final poignee = tester.ensureSemantics();
        depotChat.historique = [messageVocalDeTest('m2')];
        await ouvrir(tester, theme: theme);

        await enregistrer(tester);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

        await tester.tap(find.byTooltip(LibellesVocal.arreterEnregistrement));
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        poignee.dispose();
      });

      testerPage('thème $nom : textes du vocal lisibles (AA)', (tester) async {
        micro.autorisation = false;
        depotChat.historique = [messageVocalDeTest('m2')];
        await ouvrir(tester, theme: theme);
        final schema = Theme.of(tester.element(find.byType(ChatPage))).colorScheme;
        final couleurs = CouleursStatut.de(Theme.of(tester.element(find.byType(ChatPage))));

        // Durée dans la bulle d'un message reçu.
        expect(contraste(couleurDuTexte(tester, find.text('0:12')), schema.surfaceContainerHighest), greaterThanOrEqualTo(4.5));

        // Explication du refus du micro.
        await enregistrer(tester);
        final explication = find.text(LibellesVocal.echecEnregistrement(const AccesMicroRefuse()));
        expect(contraste(couleurDuTexte(tester, explication), couleurs.fondAttention), greaterThanOrEqualTo(4.5));

        // Chronomètre et motif d'un refus d'envoi.
        micro.autorisation = true;
        await tester.tap(find.byTooltip(LibellesVocal.fermer));
        await tester.pumpAndSettle();
        await enregistrer(tester);
        expect(contraste(couleurDuTexte(tester, find.text('0:00 / 1:00')), schema.surface), greaterThanOrEqualTo(4.5));
        minuteur.dernier.ecoule = const Duration(seconds: 4);
        await tester.tap(find.byTooltip(LibellesVocal.arreterEnregistrement));
        await tester.pumpAndSettle();
        // Durée de l'aperçu (texte de 12 sp : 4,5:1 exigés, l'accent du thème clair n'y suffit pas).
        expect(contraste(couleurDuTexte(tester, find.text('0:04')), schema.surface), greaterThanOrEqualTo(4.5));
        depotVocal.erreurEnvoi = const ValidationFailure('Format non accepté');
        await tester.tap(find.byTooltip(LibellesVocal.envoyer));
        await tester.pumpAndSettle();
        final motif = find.text('Format non accepté Supprimez-le et enregistrez-en un autre.');
        expect(contraste(couleurDuTexte(tester, motif), schema.surface), greaterThanOrEqualTo(4.5));
      });
    }

    // Bulles et zone de saisie seules : l'en-tête de la page (titre sur deux lignes) n'est pas l'objet de
    // ce test.
    testerPage('texte agrandi (× 2) sur un petit écran : pas de débordement', (tester) async {
      creerCubits();
      final controleur = TextEditingController();
      addTearDown(controleur.dispose);
      tester.view.devicePixelRatio = 3;
      tester.view.physicalSize = const Size(320 * 3, 800 * 3);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        builder: (context, enfant) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
          child: enfant!,
        ),
        home: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: enregistrement),
            BlocProvider.value(value: lecture),
          ],
          child: Scaffold(
            body: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    children: [
                      MessageBubble(message: messageVocalDeTest('m2'), isMine: false),
                      MessageBubble(message: messageVocalDeTest('m3', auteurId: 'u-client-1'), isMine: true),
                    ],
                  ),
                ),
                ZoneSaisieChat(
                  controleur: controleur,
                  envoiTexteEnCours: false,
                  onEnvoyerTexte: () {},
                  onEnvoyerVocal: () {},
                ),
              ],
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await enregistrer(tester);
      expect(tester.takeException(), isNull);
      minuteur.dernier.ecoule = const Duration(seconds: 4);
      await tester.tap(find.byTooltip(LibellesVocal.arreterEnregistrement));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
