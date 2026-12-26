import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/cause_echec_chargement.dart';
import 'package:kartier_mobile/features/revue/domain/entities/revue_demande.dart';
import 'package:kartier_mobile/features/revue/domain/entities/saisie_revue.dart';
import 'package:kartier_mobile/features/revue/presentation/libelles_revue.dart';
import 'package:kartier_mobile/features/revue/presentation/viewmodels/revue_cubit.dart';

DateTime _identite(DateTime instant) => instant;

void main() {
  group('instant (échéance, fin du délai)', () {
    final maintenant = DateTime.utc(2026, 12, 26, 9);

    test('même année : jour, mois en toutes lettres, heure', () {
      expect(
        LibellesRevue.instant(DateTime.utc(2026, 12, 28, 14, 30), maintenant: maintenant, versHeureLocale: _identite),
        '28 décembre à 14:30',
      );
    });

    test('premier du mois : « 1er » ; heures et minutes sur deux chiffres', () {
      expect(
        LibellesRevue.instant(DateTime.utc(2026, 3, 1, 8, 5), maintenant: maintenant, versHeureLocale: _identite),
        '1er mars à 08:05',
      );
    });

    test('autre année : l’année est écrite', () {
      expect(
        LibellesRevue.instant(DateTime.utc(2025, 12, 31, 23, 59), maintenant: maintenant, versHeureLocale: _identite),
        '31 décembre 2025 à 23:59',
      );
      expect(
        LibellesRevue.instant(DateTime.utc(2027, 1, 2, 0, 0), maintenant: maintenant, versHeureLocale: _identite),
        '2 janvier 2027 à 00:00',
      );
    });

    test('l’année comparée est celle de l’horloge reçue, pas la date du jour', () {
      // 2031 : loin de toute date réelle d'exécution.
      expect(
        LibellesRevue.instant(DateTime.utc(2031, 6, 15, 10), maintenant: DateTime.utc(2031, 6, 1), versHeureLocale: _identite),
        '15 juin à 10:00',
      );
    });

    test('affiché à l’heure locale de l’appareil (conversion injectée), année comprise', () {
      // Échéance UTC du 31/12 à 23:30 vue d'un appareil en UTC+1 : 1er janvier, autre année.
      DateTime utcPlusUne(DateTime instant) {
        final decale = instant.toUtc().add(const Duration(hours: 1));
        return DateTime(decale.year, decale.month, decale.day, decale.hour, decale.minute);
      }

      expect(
        LibellesRevue.instant(DateTime.utc(2026, 12, 31, 23, 30), maintenant: DateTime.utc(2026, 12, 30, 12), versHeureLocale: utcPlusUne),
        '1er janvier 2027 à 00:30',
      );
    });

    test('l’année de référence est aussi celle de l’heure locale (réveillon vu d’un autre fuseau)', () {
      DateTime utcPlusUne(DateTime instant) {
        final decale = instant.toUtc().add(const Duration(hours: 1));
        return DateTime(decale.year, decale.month, decale.day, decale.hour, decale.minute);
      }

      // 31/12 à 23:30 UTC = 1er janvier 2027 à 00:30 sur l'appareil : l'échéance du 2 janvier 2027
      // est de la même année locale.
      expect(
        LibellesRevue.instant(DateTime.utc(2027, 1, 2, 10), maintenant: DateTime.utc(2026, 12, 31, 23, 30), versHeureLocale: utcPlusUne),
        '2 janvier à 11:00',
      );
    });

    test('conversion par défaut : heure locale de l’appareil (jamais l’instant UTC brut)', () {
      final instant = DateTime.utc(2026, 12, 28, 14, 30);

      expect(heureLocaleDeLAppareil(instant), instant.toLocal());
      expect(heureLocaleDeLAppareil(instant).isUtc, isFalse);
    });

    test('par défaut : conversion vers l’heure locale de l’appareil', () {
      final instant = DateTime.utc(2026, 12, 28, 14, 30);
      final local = instant.toLocal();
      final attendu = LibellesRevue.instant(instant, maintenant: maintenant, versHeureLocale: (_) => local);

      expect(LibellesRevue.instant(instant, maintenant: maintenant), attendu);
    });

    test('les douze mois', () {
      final mois = [
        'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
        'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
      ];
      for (var m = 1; m <= 12; m++) {
        expect(
          LibellesRevue.instant(DateTime.utc(2026, m, 15, 12), maintenant: maintenant, versHeureLocale: _identite),
          '15 ${mois[m - 1]} à 12:00',
        );
      }
    });
  });

  group('autre partie', () {
    test('le client note son prestataire, le prestataire son client', () {
      expect(LibellesRevue.autrePartie(RoleRevue.client), 'votre prestataire');
      expect(LibellesRevue.autrePartie(RoleRevue.prestataire), 'votre client');
    });
  });

  group('notes', () {
    test('qualificatif de chaque note', () {
      expect([for (var n = 1; n <= 5; n++) LibellesRevue.qualificatif(n)],
          ['Très mauvais', 'Mauvais', 'Correct', 'Bien', 'Excellent']);
    });

    test('étoile du sélecteur, lue par le lecteur d’écran', () {
      expect(LibellesRevue.etoile(1), '1 étoile sur 5 : Très mauvais');
      expect(LibellesRevue.etoile(4), '4 étoiles sur 5 : Bien');
    });

    test('note écrite, et telle que lue par le lecteur d’écran', () {
      expect(LibellesRevue.noteSur5(3), '3/5');
      expect(LibellesRevue.noteSemantique(3), '3 sur 5');
    });

    test('erreurs de saisie', () {
      expect(LibellesRevue.erreurSaisie(ErreurSaisieRevue.noteAbsente), 'Choisissez une note de 1 à 5 étoiles.');
      expect(LibellesRevue.erreurSaisie(ErreurSaisieRevue.noteHorsBornes), 'Choisissez une note de 1 à 5 étoiles.');
      expect(LibellesRevue.erreurSaisie(ErreurSaisieRevue.commentaireTropLong),
          'Votre commentaire dépasse 500 caractères.');
    });
  });

  group('annonce d’une note envoyée ou refusée', () {
    test('enregistrée : succès', () {
      expect(LibellesRevue.annonce(const NotationEnregistree()),
          const AnnonceRevue('Votre note est envoyée.', TonAnnonce.succes));
    });

    test('ignorée : rien à annoncer', () {
      expect(LibellesRevue.annonce(const NotationIgnoree()), isNull);
    });

    test('refusée (409) : le motif du serveur, sinon un message général ; ton « attention »', () {
      expect(LibellesRevue.annonce(const NotationRefusee('Vous avez déjà évalué cette demande')),
          const AnnonceRevue('Vous avez déjà évalué cette demande', TonAnnonce.attention));
      expect(
        LibellesRevue.annonce(const NotationRefusee(null)),
        const AnnonceRevue(
          'Votre note n’a pas été enregistrée : l’évaluation de cette demande a changé.',
          TonAnnonce.attention,
        ),
      );
    });

    test('échouée : message par cause, jamais de texte technique ; ton « danger »', () {
      final attendus = {
        const NotationEchouee(CauseEchecNotation.horsLigne):
            'Pas de connexion internet : votre note n’a pas été envoyée. Réessayez une fois connecté.',
        const NotationEchouee(CauseEchecNotation.saisieRefusee):
            'Votre note n’a pas été acceptée. Vérifiez-la, puis réessayez.',
        const NotationEchouee(CauseEchecNotation.saisieRefusee, motif: 'La note doit être comprise entre 1 et 5'):
            'La note doit être comprise entre 1 et 5',
        const NotationEchouee(CauseEchecNotation.inaccessible):
            'Cette demande ne vous est plus accessible : votre note n’a pas été envoyée.',
        const NotationEchouee(CauseEchecNotation.inconnue):
            'Votre note n’a pas pu être envoyée. Réessayez dans un instant.',
      };
      for (final MapEntry(key: resultat, value: message) in attendus.entries) {
        expect(LibellesRevue.annonce(resultat), AnnonceRevue(message, TonAnnonce.danger), reason: '$resultat');
      }
    });
  });

  group('échec du chargement', () {
    test('titre et message par cause', () {
      expect(LibellesRevue.echecChargement(CauseEchecChargement.horsLigne),
          ('Pas de connexion internet', 'Vérifiez votre connexion, puis réessayez.'));
      expect(LibellesRevue.echecChargement(CauseEchecChargement.introuvable),
          ('Évaluation indisponible', 'Cette demande est introuvable, ou ne vous concerne pas.'));
      expect(LibellesRevue.echecChargement(CauseEchecChargement.inconnue),
          ('Évaluation indisponible', 'L’évaluation n’a pas pu être chargée. Réessayez dans un instant.'));
    });
  });
}
