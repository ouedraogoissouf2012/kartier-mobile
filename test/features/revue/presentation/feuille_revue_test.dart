import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/core/theme/couleurs_statut.dart';
import 'package:kartier_mobile/features/revue/domain/entities/revue_demande.dart';
import 'package:kartier_mobile/features/revue/domain/entities/saisie_revue.dart';
import 'package:kartier_mobile/features/revue/domain/repositories/revue_repository.dart';
import 'package:kartier_mobile/features/revue/presentation/demande_evaluee.dart';
import 'package:kartier_mobile/features/revue/presentation/libelles_revue.dart';
import 'package:kartier_mobile/features/revue/presentation/views/feuille_revue.dart';
import 'package:kartier_mobile/features/revue/presentation/widgets/bandeau_revue.dart';
import 'package:kartier_mobile/injection/injection.dart';
import 'package:kartier_mobile/main.dart';

import '../../../helpers/accessibilite.dart';
import '../fakes/fake_revue_repository.dart';
import '../fakes/revues_exemples.dart';

// Ouvre la VRAIE feuille d'évaluation (bottom sheet modal, cubit, formulaire) par
// `ouvrirFeuilleRevue`, comme le font les cartes des demandes ; seul le dépôt est en mémoire.

const _demande = DemandeEvaluee(
  id: idDemandeExemple,
  titre: 'Fuite sous l’évier',
  clientNom: 'Yao Kouassi',
  prestataireNom: 'Awa Koné',
);

/// Samedi 26 décembre 2026, 9 h : l'échéance des exemples (28/12) est de la même année.
final _maintenant = DateTime.utc(2026, 12, 26, 9);

const _envoyer = 'Envoyer ma note';
const _explication = 'Évaluation en double aveugle : votre prestataire ne verra votre note qu’après avoir donné '
    'la sienne, ou à l’échéance ; vous découvrirez la sienne au même moment. Une note envoyée ne peut plus '
    'être modifiée.';

/// Défauts connus de la palette CLAIRE (#43), hors du périmètre de #11 : texte blanc des boutons
/// pleins terracotta (2,97:1), texte terracotta des boutons contour (2,97:1).
const _defautsConnusPaletteClaire = {_envoyer, 'Réessayer', 'Ouvrir'};

void main() {
  late FakeRevueRepository depot;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() {
    depot = FakeRevueRepository();
    getIt.registerSingleton<RevueRepository>(depot);
  });

  tearDown(() => getIt.reset());

  String date(DateTime instant, {DateTime? maintenant}) =>
      LibellesRevue.instant(instant, maintenant: maintenant ?? _maintenant);

  /// Ouvre la feuille depuis un écran hôte, comme une carte de demande.
  Future<void> ouvrir(
    WidgetTester tester, {
    ThemeData Function() theme = buildTheme,
    double echelleTexte = 1,
    double largeur = 360,
    double hauteur = 780,
    bool chargementRetenu = false,
    DateTime? maintenant,
  }) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = Size(largeur * 3, hauteur * 3);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: theme(),
      builder: (context, enfant) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(echelleTexte)),
        child: enfant!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => ouvrirFeuilleRevue(context, _demande, horloge: () => maintenant ?? _maintenant),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Ouvrir'));
    if (chargementRetenu) {
      // Un indicateur de progression tourne sans fin : laisser passer l'ouverture seulement.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    } else {
      await tester.pumpAndSettle();
    }
  }

  Finder etoile(int note) => find.byKey(ValueKey('etoile-$note'));

  Finder commentaire() => find.byType(TextFormField);

  Finder bouton(String texte) =>
      find.ancestor(of: find.text(texte), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton));

  /// Fait défiler la feuille jusqu'à [cible], puis la touche.
  Future<void> toucher(WidgetTester tester, Finder cible) async {
    await tester.ensureVisible(cible);
    await tester.pumpAndSettle();
    await tester.tap(cible);
    await tester.pumpAndSettle();
  }

  Future<void> saisir(WidgetTester tester, {int? note, String texte = ''}) async {
    if (note != null) await toucher(tester, etoile(note));
    if (texte.isNotEmpty) {
      await tester.ensureVisible(commentaire());
      await tester.enterText(commentaire(), texte);
      await tester.pumpAndSettle();
    }
  }

  SemanticsNode semantique(WidgetTester tester, Finder cible) => tester.getSemantics(cible);

  group('ouverture', () {
    testWidgets('pendant la lecture : titre, demande et indicateur annoncé', (tester) async {
      final poignee = tester.ensureSemantics();
      depot.consultationRetenue = Completer<void>();
      await ouvrir(tester, chargementRetenu: true);

      expect(find.text('Évaluation'), findsOneWidget);
      expect(find.text('Fuite sous l’évier'), findsOneWidget);
      expect(find.bySemanticsLabel('Chargement de l’évaluation'), findsOneWidget);
      expect(find.text(_envoyer), findsNothing);

      depot.consultationRetenue!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Notez votre prestataire'), findsOneWidget);
      poignee.dispose();
    });

    testWidgets('lit la revue de CETTE demande, une seule fois', (tester) async {
      await ouvrir(tester);

      expect(depot.consultations, [idDemandeExemple]);
    });

    testWidgets('« Évaluation » annoncé comme titre', (tester) async {
      final poignee = tester.ensureSemantics();
      await ouvrir(tester);

      expect(semantique(tester, find.text('Évaluation')), containsSemantics(isHeader: true));
      expect(semantique(tester, find.text('Notez votre prestataire')), containsSemantics(isHeader: true));
      poignee.dispose();
    });
  });

  group('à noter', () {
    testWidgets('client : il note son prestataire, avant l’échéance, et la règle est expliquée', (tester) async {
      await ouvrir(tester, hauteur: 1400);

      expect(find.text('Prestation avec Awa Koné'), findsOneWidget);
      expect(find.text('Notez votre prestataire'), findsOneWidget);
      expect(find.text('À donner avant le ${date(echeanceExemple)}.'), findsOneWidget);
      expect(find.text(_explication), findsOneWidget);
      expect(find.text('Votre note'), findsOneWidget);
      expect(find.text('Aucune note choisie'), findsOneWidget);
      expect(find.text('Commentaire (facultatif)'), findsOneWidget);
      expect(find.text(_envoyer), findsOneWidget);
    });

    testWidgets('l’échéance est datée par l’horloge reçue : autre année, année écrite', (tester) async {
      await ouvrir(tester, hauteur: 1400, maintenant: DateTime.utc(2031, 1, 6, 10));

      expect(find.text('À donner avant le ${date(echeanceExemple, maintenant: DateTime.utc(2031, 1, 6, 10))}.'),
          findsOneWidget);
      expect(find.textContaining('2026 à'), findsOneWidget);
    });

    testWidgets('prestataire : il note son client', (tester) async {
      depot.revue = revueANoter(role: RoleRevue.prestataire);
      await ouvrir(tester, hauteur: 1400);

      expect(find.text('Prestation avec Yao Kouassi'), findsOneWidget);
      expect(find.text('Notez votre client'), findsOneWidget);
      expect(find.textContaining('votre client ne verra votre note'), findsOneWidget);
    });

    testWidgets('toucher une étoile : les étoiles jusqu’à elle se remplissent, la note est écrite', (tester) async {
      await ouvrir(tester, hauteur: 1400);

      await saisir(tester, note: 4);

      expect(find.text('4/5 · Bien'), findsOneWidget);
      for (var n = 1; n <= 5; n++) {
        final icone = tester.widget<Icon>(find.descendant(of: etoile(n), matching: find.byType(Icon)));
        expect(icone.icon, n <= 4 ? Icons.star_rounded : Icons.star_border_rounded, reason: 'étoile $n');
      }

      await saisir(tester, note: 2);
      expect(find.text('2/5 · Mauvais'), findsOneWidget);
    });

    testWidgets('sans note : erreur sous les étoiles, rien n’est envoyé', (tester) async {
      await ouvrir(tester, hauteur: 1400);

      await toucher(tester, find.text(_envoyer));

      expect(find.text('Choisissez une note de 1 à 5 étoiles.'), findsOneWidget);
      expect(depot.notations, isEmpty);

      // Choisir une note retire l'erreur.
      await saisir(tester, note: 3);
      expect(find.text('Choisissez une note de 1 à 5 étoiles.'), findsNothing);
    });

    testWidgets('commentaire de plus de 500 caractères : signalé dès la saisie, jamais tronqué, rien n’est envoyé',
        (tester) async {
      await ouvrir(tester, hauteur: 1400);
      final long = 'a' * 501;

      await saisir(tester, note: 4, texte: long);

      expect(find.text('Votre commentaire dépasse 500 caractères.'), findsOneWidget);
      expect(tester.widget<TextFormField>(commentaire()).controller!.text, long);

      await toucher(tester, find.text(_envoyer));
      expect(depot.notations, isEmpty);

      await tester.enterText(commentaire(), 'a' * 500);
      await tester.pumpAndSettle();
      expect(find.text('Votre commentaire dépasse 500 caractères.'), findsNothing);
    });

    testWidgets('envoi : note et commentaire nettoyé ; puis « en attente de l’autre partie »', (tester) async {
      await ouvrir(tester, hauteur: 1400);

      await saisir(tester, note: 4, texte: '  Travail soigné, ponctuel.  ');
      await toucher(tester, find.text(_envoyer));

      expect(depot.notations, [
        (demandeId: idDemandeExemple, saisie: SaisieRevue.valider(note: 4, commentaire: 'Travail soigné, ponctuel.')!),
      ]);
      expect(find.text('En attente de l’autre partie'), findsOneWidget);
      expect(
        find.text('Votre note est enregistrée. Les deux notes seront révélées dès que votre prestataire aura donné '
            'la sienne, ou au plus tard le ${date(echeanceExemple)}.'),
        findsOneWidget,
      );
      expect(find.text('4/5'), findsOneWidget);
      expect(find.text('Travail soigné, ponctuel.'), findsOneWidget);
      expect(find.text('Votre note est envoyée.'), findsOneWidget);
      expect(find.text(_envoyer), findsNothing);
      expect(find.byType(TextFormField), findsNothing);
    });

    testWidgets('pendant l’envoi : saisie figée, bouton inactif, un seul envoi malgré un second toucher',
        (tester) async {
      await ouvrir(tester, hauteur: 1400);
      await saisir(tester, note: 5, texte: 'Parfait');
      depot.notationRetenue = Completer<void>();

      await tester.tap(find.text(_envoyer));
      await tester.pump();

      expect(find.text('Envoi en cours…'), findsOneWidget);
      expect(tester.widget<ButtonStyleButton>(bouton('Envoi en cours…')).onPressed, isNull);
      expect(tester.widget<IconButton>(etoile(1)).onPressed, isNull);
      expect(tester.widget<TextField>(find.byType(TextField)).readOnly, isTrue);
      await tester.tap(find.text('Envoi en cours…'), warnIfMissed: false);
      await tester.pump();
      expect(depot.notations, hasLength(1));

      depot.notationRetenue!.complete();
      await tester.pumpAndSettle();
      expect(find.text('En attente de l’autre partie'), findsOneWidget);
    });

    testWidgets('nouvel envoi : l’annonce précédente disparaît pendant l’envoi', (tester) async {
      await ouvrir(tester, hauteur: 1400);
      depot.erreurNotation = const NetworkFailure();
      await saisir(tester, note: 3);
      await toucher(tester, find.text(_envoyer));
      expect(find.textContaining('Pas de connexion internet'), findsOneWidget);

      depot
        ..erreurNotation = null
        ..notationRetenue = Completer<void>();
      await tester.tap(find.text(_envoyer));
      await tester.pump();

      expect(find.text('Envoi en cours…'), findsOneWidget);
      expect(find.byType(BandeauRevue), findsNothing);

      depot.notationRetenue!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Votre note est envoyée.'), findsOneWidget);
    });

    testWidgets('seconde note : les deux notes sont révélées aussitôt', (tester) async {
      depot.noteCacheeDeLAutre = noteExemple(note: 5, commentaire: 'Client très agréable');
      await ouvrir(tester, hauteur: 1400);

      await saisir(tester, note: 4);
      await toucher(tester, find.text(_envoyer));

      expect(find.text('Notes révélées'), findsOneWidget);
      expect(find.text('Note de votre prestataire'), findsOneWidget);
      expect(find.text('5/5'), findsOneWidget);
      expect(find.text('Client très agréable'), findsOneWidget);
      expect(find.text('Votre note'), findsOneWidget);
      expect(find.text('4/5'), findsOneWidget);
    });

    testWidgets('409 : motif du serveur annoncé, état relu (close), plus de formulaire', (tester) async {
      await ouvrir(tester, hauteur: 1400);
      depot
        ..erreurNotation = const ConflictFailure('Le délai d’évaluation de cette demande est écoulé')
        ..revue = revueClose();

      await saisir(tester, note: 4);
      await toucher(tester, find.text(_envoyer));

      expect(find.text('Le délai d’évaluation de cette demande est écoulé'), findsOneWidget);
      expect(find.text('Évaluation close'), findsOneWidget);
      expect(find.text(_envoyer), findsNothing);
      expect(depot.consultations, hasLength(2));
    });

    testWidgets('409 déjà notée ailleurs : la note enregistrée est montrée', (tester) async {
      await ouvrir(tester, hauteur: 1400);
      depot
        ..erreurNotation = const ConflictFailure('Vous avez déjà évalué cette demande')
        ..revue = revueEnAttente(noteDonnee: noteExemple(note: 2, commentaire: 'Retard'));

      await saisir(tester, note: 4);
      await toucher(tester, find.text(_envoyer));

      expect(find.text('Vous avez déjà évalué cette demande'), findsOneWidget);
      expect(find.text('En attente de l’autre partie'), findsOneWidget);
      expect(find.text('2/5'), findsOneWidget);
      expect(find.text('Retard'), findsOneWidget);
    });

    testWidgets('hors ligne : annonce, saisie conservée, nouvel essai réussi', (tester) async {
      await ouvrir(tester, hauteur: 1400);
      depot.erreurNotation = const NetworkFailure();

      await saisir(tester, note: 3, texte: 'Correct');
      await toucher(tester, find.text(_envoyer));

      expect(find.text('Pas de connexion internet : votre note n’a pas été envoyée. Réessayez une fois connecté.'),
          findsOneWidget);
      expect(find.text('3/5 · Correct'), findsOneWidget);
      expect(tester.widget<TextFormField>(commentaire()).controller!.text, 'Correct');

      depot.erreurNotation = null;
      await toucher(tester, find.text(_envoyer));

      expect(depot.notations, hasLength(2));
      expect(depot.notations.last.saisie, SaisieRevue.valider(note: 3, commentaire: 'Correct'));
      expect(find.text('Votre note est envoyée.'), findsOneWidget);
      expect(find.textContaining('Pas de connexion internet'), findsNothing);
    });
  });

  group('autres états (décidés par le serveur)', () {
    testWidgets('en attente : délai, note donnée', (tester) async {
      depot.revue = revueEnAttente(role: RoleRevue.prestataire, noteDonnee: noteExemple(note: 5, commentaire: null));
      await ouvrir(tester);

      expect(find.text('En attente de l’autre partie'), findsOneWidget);
      expect(find.textContaining('dès que votre client aura donné la sienne'), findsOneWidget);
      expect(find.text('Votre note'), findsOneWidget);
      expect(find.text('5/5'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
    });

    testWidgets('révélée sans note du lecteur : celle de l’autre partie, et pourquoi la sienne manque', (tester) async {
      depot.revue = revueRevelee(noteRecue: noteExemple(note: 2, commentaire: 'Absent au rendez-vous'));
      await ouvrir(tester);

      expect(find.text('Notes révélées'), findsOneWidget);
      expect(find.text('Note de votre prestataire'), findsOneWidget);
      expect(find.text('Absent au rendez-vous'), findsOneWidget);
      expect(find.text('Vous n’avez pas donné de note : le délai a pris fin le ${date(echeanceExemple)}.'),
          findsOneWidget);
    });

    testWidgets('close avec la note du lecteur', (tester) async {
      depot.revue = revueClose(noteDonnee: noteExemple());
      await ouvrir(tester);

      expect(find.text('Évaluation close'), findsOneWidget);
      expect(
        find.text('Le délai a pris fin le ${date(echeanceExemple)} sans note de votre prestataire. '
            'Votre note lui est désormais visible.'),
        findsOneWidget,
      );
      expect(find.text('4/5'), findsOneWidget);
    });

    testWidgets('close sans aucune note', (tester) async {
      depot.revue = revueClose();
      await ouvrir(tester);

      expect(find.text('Le délai a pris fin le ${date(echeanceExemple)} sans qu’aucune note ne soit donnée.'),
          findsOneWidget);
      expect(find.text('Votre note'), findsNothing);
    });

    testWidgets('non évaluable : expliqué, rien à saisir', (tester) async {
      depot.revue = revueNonEvaluable();
      await ouvrir(tester);

      expect(find.text('Évaluation indisponible'), findsOneWidget);
      expect(find.text('Seule une prestation terminée, entre un client et un prestataire, peut être évaluée.'),
          findsOneWidget);
      expect(find.text(_envoyer), findsNothing);
    });
  });

  group('échec du chargement', () {
    testWidgets('hors ligne : message, « Réessayer » relit la revue', (tester) async {
      depot.erreurConsultation = const NetworkFailure();
      await ouvrir(tester);

      expect(find.text('Pas de connexion internet'), findsOneWidget);
      expect(find.text('Vérifiez votre connexion, puis réessayez.'), findsOneWidget);

      depot.erreurConsultation = null;
      await toucher(tester, find.text('Réessayer'));

      expect(depot.consultations, hasLength(2));
      expect(find.text('Notez votre prestataire'), findsOneWidget);
    });

    for (final (nom, erreur) in [
      ('demande d’autrui (403)', const ForbiddenFailure()),
      ('demande inconnue (404)', const NotFoundFailure('Demande introuvable')),
    ]) {
      testWidgets('$nom : même message, rien à réessayer', (tester) async {
        depot.erreurConsultation = erreur;
        await ouvrir(tester);

        expect(find.text('Cette demande est introuvable, ou ne vous concerne pas.'), findsOneWidget);
        expect(find.text('Réessayer'), findsNothing);
      });
    }
  });

  group('accessibilité', () {
    testWidgets('chaque étoile est un bouton radio libellé, coché quand il porte la note', (tester) async {
      final poignee = tester.ensureSemantics();
      await ouvrir(tester, hauteur: 1400);

      for (var n = 1; n <= 5; n++) {
        expect(
          semantique(tester, etoile(n)),
          containsSemantics(
            label: LibellesRevue.etoile(n),
            hasCheckedState: true,
            isChecked: false,
            isInMutuallyExclusiveGroup: true,
            isEnabled: true,
            hasTapAction: true,
            isFocusable: true,
          ),
          reason: 'étoile $n',
        );
      }

      await saisir(tester, note: 4);
      expect(semantique(tester, etoile(4)), containsSemantics(label: '4 étoiles sur 5 : Bien', isChecked: true));
      for (final n in [1, 2, 3, 5]) {
        expect(semantique(tester, etoile(n)), containsSemantics(isChecked: false), reason: 'étoile $n');
      }
      poignee.dispose();
    });

    testWidgets('une étoile se choisit par l’action du lecteur d’écran', (tester) async {
      final poignee = tester.ensureSemantics();
      await ouvrir(tester, hauteur: 1400);

      tester.semantics.tap(find.semantics.byLabel('3 étoiles sur 5 : Correct'));
      await tester.pumpAndSettle();

      expect(find.text('3/5 · Correct'), findsOneWidget);
      expect(semantique(tester, etoile(3)), containsSemantics(isChecked: true));
      poignee.dispose();
    });

    testWidgets('étoiles : cibles d’au moins 48 dp', (tester) async {
      await ouvrir(tester, hauteur: 1400);

      for (var n = 1; n <= 5; n++) {
        final taille = tester.getSize(etoile(n));
        expect(taille.width, greaterThanOrEqualTo(48), reason: 'étoile $n');
        expect(taille.height, greaterThanOrEqualTo(48), reason: 'étoile $n');
      }
    });

    for (final (nom, theme) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
      testWidgets('thème $nom : cibles tactiles et libellés (recommandations Android et Flutter)', (tester) async {
        final poignee = tester.ensureSemantics();
        await ouvrir(tester, theme: theme, hauteur: 1400);

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        poignee.dispose();
      });

      testWidgets('thème $nom : contrastes AA des textes de chaque état', (tester) async {
        final poignee = tester.ensureSemantics();
        final toleres = nom == 'clair' ? _defautsConnusPaletteClaire : const <String>{};

        // À noter, formulaire en erreur.
        await ouvrir(tester, theme: theme, hauteur: 1400);
        await toucher(tester, find.text(_envoyer));
        expect(find.text('Choisissez une note de 1 à 5 étoiles.'), findsOneWidget);
        expect((await libellesEnEchecDeContraste(tester)).difference(toleres), isEmpty, reason: 'à noter');

        // Note envoyée, en attente : bandeau de succès et note donnée.
        await saisir(tester, note: 4, texte: 'Travail soigné');
        await toucher(tester, find.text(_envoyer));
        expect(find.text('Votre note est envoyée.'), findsOneWidget);
        expect((await libellesEnEchecDeContraste(tester)).difference(toleres), isEmpty, reason: 'en attente');

        poignee.dispose();
      });

      testWidgets('thème $nom : étoiles, erreur et bandeaux lisibles sur la feuille', (tester) async {
        await ouvrir(tester, theme: theme, hauteur: 1400);
        final fond = tester
            .widget<Material>(find.descendant(of: find.byType(BottomSheet), matching: find.byType(Material)).first)
            .color!;

        // Erreur de la note (envoi sans note) : 4,5:1 au moins, ce que `error` clair n'atteint pas.
        await toucher(tester, find.text(_envoyer));
        expect(contraste(couleurDuTexte(tester, find.text('Choisissez une note de 1 à 5 étoiles.')), fond),
            greaterThanOrEqualTo(4.5));

        await saisir(tester, note: 2);
        Color couleurEtoile(int n) =>
            tester.widget<Icon>(find.descendant(of: etoile(n), matching: find.byType(Icon))).color!;
        // Composants d'interface : 3:1 au moins (WCAG 1.4.11), pleine comme évidée.
        expect(contraste(couleurEtoile(1), fond), greaterThanOrEqualTo(3), reason: 'étoile pleine');
        expect(contraste(couleurEtoile(5), fond), greaterThanOrEqualTo(3), reason: 'étoile évidée');

        // Textes : 4,5:1 au moins.
        expect(contraste(couleurDuTexte(tester, find.text('2/5 · Mauvais')), fond), greaterThanOrEqualTo(4.5));
        await tester.enterText(commentaire(), 'a' * 501);
        await tester.pumpAndSettle();
        expect(contraste(couleurDuTexte(tester, find.text('Votre commentaire dépasse 500 caractères.')), fond),
            greaterThanOrEqualTo(4.5));
      });
    }

    for (final (nom, theme) in [('clair', buildTheme), ('sombre', buildDarkTheme)]) {
      for (final (ton, resultat, jetons) in [
        ('succès', () => depot.erreurNotation = null, (CouleursStatut s) => (s.fondSucces, s.contenuSucces)),
        (
          'attention (409)',
          () => depot.erreurNotation = const ConflictFailure('Vous avez déjà évalué cette demande'),
          (CouleursStatut s) => (s.fondAttention, s.contenuAttention),
        ),
        (
          'danger (hors ligne)',
          () => depot.erreurNotation = const NetworkFailure(),
          (CouleursStatut s) => (s.fondDanger, s.contenuDanger),
        ),
      ]) {
        testWidgets('thème $nom : bandeau $ton lisible (AA) et annoncé dès qu’il paraît', (tester) async {
          final poignee = tester.ensureSemantics();
          await ouvrir(tester, theme: theme, hauteur: 1400);
          resultat();

          await saisir(tester, note: 4);
          await toucher(tester, find.text(_envoyer));

          final bandeau = find.byType(BandeauRevue);
          expect(bandeau, findsOneWidget);
          final fond = (tester.widget<DecoratedBox>(
            find.descendant(of: bandeau, matching: find.byType(DecoratedBox)).first,
          ).decoration as BoxDecoration)
              .color!;
          final texte = find.descendant(of: bandeau, matching: find.byType(Text));
          expect(contraste(couleurDuTexte(tester, texte), fond), greaterThanOrEqualTo(4.5));
          expect(semantique(tester, texte), containsSemantics(isLiveRegion: true));
          // Le ton se lit aussi par les jetons de statut du thème courant.
          final (fondAttendu, contenuAttendu) = jetons(CouleursStatut.de(theme()));
          expect(fond, fondAttendu);
          expect(couleurDuTexte(tester, texte), contenuAttendu);
          poignee.dispose();
        });
      }
    }

    testWidgets('texte agrandi (× 2) sur petit écran : rien ne déborde, tout reste atteignable', (tester) async {
      await ouvrir(tester, echelleTexte: 2, largeur: 320, hauteur: 640);

      expect(tester.takeException(), isNull);
      await saisir(tester, note: 5, texte: 'Très bien');
      await toucher(tester, find.text(_envoyer));

      expect(tester.takeException(), isNull);
      expect(depot.notations, hasLength(1));
      expect(find.text('En attente de l’autre partie'), findsOneWidget);
    });

    testWidgets('texte agrandi : l’annonce d’un échec, sous le formulaire, est amenée à l’écran', (tester) async {
      await ouvrir(tester, echelleTexte: 2, largeur: 320, hauteur: 640);
      depot.erreurNotation = const NetworkFailure();
      await saisir(tester, note: 3);
      // Le bouton d'envoi tout en bas de l'écran : ce qui le suit est hors de vue.
      tester
          .state<ScrollableState>(
            find.descendant(of: find.byType(FeuilleRevue), matching: find.byType(Scrollable)).first,
          )
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      unawaited(Scrollable.ensureVisible(
        tester.element(find.text(_envoyer)),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text(_envoyer)).bottom, greaterThan(640 - 100), reason: 'bouton en bas de l’écran');

      await tester.tap(find.text(_envoyer));
      await tester.pumpAndSettle();

      final annonce = tester.getRect(find.byType(BandeauRevue));
      expect(annonce.bottom, lessThanOrEqualTo(640));
      expect(annonce.top, greaterThanOrEqualTo(0));
    });

    for (final etat in [revueEnAttente(), revueRevelee(noteDonnee: noteExemple()), revueClose(), revueNonEvaluable()]) {
      testWidgets('texte agrandi (× 2), ${etat.statut.name} : rien ne déborde', (tester) async {
        depot.revue = etat;
        await ouvrir(tester, echelleTexte: 2, largeur: 320, hauteur: 640);

        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('clavier ouvert : la feuille remonte au-dessus et l’envoi reste atteignable', (tester) async {
      await ouvrir(tester, largeur: 360, hauteur: 640);
      await saisir(tester, note: 4);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text(_envoyer));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text(_envoyer)).bottom, lessThanOrEqualTo(640 - 300));
      await tester.tap(find.text(_envoyer));
      await tester.pumpAndSettle();
      expect(depot.notations, hasLength(1));
    });
  });
}
