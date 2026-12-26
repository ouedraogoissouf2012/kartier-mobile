import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/dossier_kyc.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/echec_photo.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/statut_kyc.dart';
import 'package:kartier_mobile/features/kyc/presentation/libelles_kyc.dart';
import 'package:kartier_mobile/features/kyc/presentation/viewmodels/apercu_kyc_cubit.dart';
import 'package:kartier_mobile/features/kyc/presentation/viewmodels/verification_identite_cubit.dart';

import '../fakes/dossiers_kyc_exemples.dart';

/// Fuseau d'Abidjan (UTC+0) rendu explicite : le poste et la CI sont en UTC, une conversion
/// « locale » ne prouverait rien.
DateTime _utc(DateTime instant) => instant.toUtc();

/// Un appareil réglé à UTC-5 (diaspora) : la date affichée suit son heure locale.
DateTime _moinsCinq(DateTime instant) => instant.toUtc().subtract(const Duration(hours: 5));

void main() {
  group('date', () {
    test('jour, mois en toutes lettres, année', () {
      expect(LibellesKyc.date(DateTime.utc(2026, 12, 24, 10), versHeureLocale: _utc), '24 décembre 2026');
    });

    test('premier du mois : « 1er »', () {
      expect(LibellesKyc.date(DateTime.utc(2027, 1, 1, 10), versHeureLocale: _utc), '1er janvier 2027');
    });

    test('à l’heure locale de l’appareil : 1er janvier 2 h UTC = 31 décembre à UTC-5', () {
      expect(LibellesKyc.date(DateTime.utc(2027, 1, 1, 2), versHeureLocale: _moinsCinq), '31 décembre 2026');
    });

    test('tous les mois', () {
      expect(
        [for (var mois = 1; mois <= 12; mois++) LibellesKyc.date(DateTime.utc(2031, mois, 15), versHeureLocale: _utc)],
        [
          '15 janvier 2031', '15 février 2031', '15 mars 2031', '15 avril 2031', '15 mai 2031', '15 juin 2031', //
          '15 juillet 2031', '15 août 2031', '15 septembre 2031', '15 octobre 2031', '15 novembre 2031',
          '15 décembre 2031',
        ],
      );
    });
  });

  group('statut', () {
    test('titres', () {
      expect([for (final s in StatutKyc.values) LibellesKyc.titreStatut(s)], [
        'Identité non vérifiée',
        'Vérification en cours',
        'Identité vérifiée',
        'Pièce refusée',
      ]);
    });

    test('tons : à faire et en attente en attention, vérifiée en succès, refusée en danger', () {
      expect([for (final s in StatutKyc.values) LibellesKyc.tonStatut(s)], [
        TonKyc.attention,
        TonKyc.attention,
        TonKyc.succes,
        TonKyc.danger,
      ]);
    });

    test('descriptions, avec leurs dates', () {
      String decrire(DossierKyc dossier) => LibellesKyc.descriptionStatut(dossier, versHeureLocale: _utc);

      expect(decrire(dossierNonSoumis), 'Envoyez une photo de votre carte nationale d’identité pour faire vérifier '
          'votre identité.');
      expect(decrire(dossierEnAttente()), 'Votre pièce, envoyée le 24 décembre 2026, est en cours d’examen. Vous '
          'recevrez une notification dès la décision.');
      expect(decrire(dossierValide()), 'Votre identité a été vérifiée le 24 décembre 2026.');
      expect(decrire(dossierRefuse()), 'Votre pièce a été refusée le 24 décembre 2026. Envoyez une nouvelle photo '
          'en tenant compte du motif.');
    });

    test('date de l’envoi, pas de la décision, pour un dossier en attente (date lointaine, 2031)', () {
      final dossier = dossierEnAttente(soumisLe: DateTime.utc(2031, 3, 1, 9));

      expect(LibellesKyc.descriptionStatut(dossier, versHeureLocale: _utc), contains('envoyée le 1er mars 2031'));
    });

    test('résumés du profil', () {
      expect(
        [
          LibellesKyc.resume(const ApercuKycChargement()),
          LibellesKyc.resume(const ApercuKycIndisponible()),
          for (final s in StatutKyc.values) LibellesKyc.resume(ApercuKycCharge(s)),
        ],
        [
          'Chargement du statut…',
          'Statut indisponible pour l’instant',
          'À faire : envoyez votre pièce d’identité',
          'En cours d’examen',
          'Identité vérifiée',
          'Pièce refusée : envoyez-en une autre',
        ],
      );
    });
  });

  group('échecs de la photo', () {
    test('chaque cas a son explication et son issue', () {
      expect(LibellesKyc.echecPhoto(const AccesCameraRefuse()), contains('réglages de Kartier'));
      expect(LibellesKyc.echecPhoto(const AccesCameraRefuse()), contains('galerie'));
      expect(LibellesKyc.echecPhoto(const AucuneCamera()), contains('galerie'));
      expect(LibellesKyc.echecPhoto(const PhotoIntrouvable()), 'La photo n’a pas pu être lue. Réessayez, ou '
          'choisissez-en une autre.');
      expect(LibellesKyc.echecPhoto(const PhotoIllisible()), contains('HEIC'));
      expect(LibellesKyc.echecPhoto(const PieceTropVolumineuse(6000000)), 'Même compressée, cette photo dépasse '
          '5 Mo. Choisissez-en une autre.');
    });

    test('photo trop grande : sa définition en mégapixels arrondie (12000 × 9000 = 108 Mpx)', () {
      expect(
        LibellesKyc.echecPhoto(const PhotoTropGrande(largeur: 12000, hauteur: 9000)),
        'Cette photo est en trop haute définition (108 Mpx). Prenez-la en définition standard, ou '
        'choisissez-en une autre.',
      );
      expect(LibellesKyc.echecPhoto(const PhotoTropGrande(largeur: 9248, hauteur: 6936)), contains('(64 Mpx)'));
      // 7500 × 7000 = 52,5 Mpx : arrondi au plus proche, pas tronqué.
      expect(LibellesKyc.echecPhoto(const PhotoTropGrande(largeur: 7500, hauteur: 7000)), contains('(53 Mpx)'));
    });
  });

  group('échecs de l’envoi', () {
    test('motif du serveur repris quand il en donne un', () {
      expect(
        LibellesKyc.echecEnvoi(const EchecEnvoi(CauseEchecEnvoi.pieceRefusee, motif: 'Format non accepté')),
        'Format non accepté',
      );
      expect(
        LibellesKyc.echecEnvoi(const EchecEnvoi(CauseEchecEnvoi.tropVolumineuse, motif: 'Au-delà de 5 Mo')),
        'Au-delà de 5 Mo',
      );
    });

    test('textes par défaut', () {
      expect([for (final cause in CauseEchecEnvoi.values) LibellesKyc.echecEnvoi(EchecEnvoi(cause))], [
        'Pas de connexion : la pièce n’est pas partie. Vérifiez votre connexion, puis réessayez.',
        'Le serveur n’accepte pas cette photo. Choisissez-en une autre.',
        'Cette photo dépasse la taille acceptée (5 Mo). Choisissez-en une autre.',
        'Votre session a expiré : reconnectez-vous pour envoyer votre pièce.',
        'La vérification d’identité est réservée aux comptes prestataires actifs.',
        'L’envoi n’a pas abouti. Réessayez dans un instant.',
      ]);
    });
  });

  test('échecs du chargement du dossier', () {
    expect([for (final cause in CauseEchecDossier.values) LibellesKyc.echecDossier(cause).$1], [
      'Pas de connexion',
      'Session expirée',
      'Réservé aux prestataires',
      'Chargement impossible',
    ]);
  });

  group('annonces après un envoi', () {
    test('réussi : succès', () {
      expect(
        LibellesKyc.annonce(const EnvoiReussi()),
        ('Pièce envoyée : elle sera examinée par l’équipe Kartier.', TonKyc.succes),
      );
    });

    test('refusé (409) : motif du serveur, ou explication par défaut, en attention', () {
      expect(LibellesKyc.annonce(const EnvoiRefuse('Examen en cours')), ('Examen en cours', TonKyc.attention));
      expect(
        LibellesKyc.annonce(const EnvoiRefuse(null)),
        ('Votre dossier a changé entre-temps : il est affiché à jour.', TonKyc.attention),
      );
    });

    test('échec ou rien fait : rien à annoncer (l’écran montre l’échec)', () {
      expect(LibellesKyc.annonce(const EnvoiEchoue(EchecEnvoi(CauseEchecEnvoi.horsLigne))), isNull);
      expect(LibellesKyc.annonce(const EnvoiIgnore()), isNull);
    });
  });

  test('progression : indéterminée, puis en pourcentage arrondi', () {
    expect(LibellesKyc.progression(null), 'Envoi en cours…');
    expect(LibellesKyc.progression(0), 'Envoi en cours : 0 %');
    expect(LibellesKyc.progression(0.456), 'Envoi en cours : 46 %');
    expect(LibellesKyc.progression(1), 'Envoi en cours : 100 %');
  });
}
