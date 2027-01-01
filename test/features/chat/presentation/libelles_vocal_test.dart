import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/chat/domain/entities/echec_enregistrement.dart';
import 'package:kartier_mobile/features/chat/presentation/libelles_vocal.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/enregistrement_vocal_cubit.dart';
import 'package:kartier_mobile/features/chat/presentation/viewmodels/lecture_vocale_cubit.dart';

void main() {
  group('durées', () {
    for (final (millisecondes, texte) in [
      (0, '0:00'),
      (999, '0:00'),
      (1000, '0:01'),
      (12340, '0:12'),
      (59999, '0:59'),
      (60000, '1:00'),
      (60500, '1:00'),
      (605000, '10:05'),
      (-5, '0:00'),
    ]) {
      test('duree($millisecondes ms) = $texte (secondes entières écoulées)', () {
        expect(LibellesVocal.duree(Duration(milliseconds: millisecondes)), texte);
      });
    }

    test('durée d’un message : au moins 0:01, comme le texte de repli du serveur', () {
      expect(LibellesVocal.dureeMessage(Duration.zero), '0:01');
      expect(LibellesVocal.dureeMessage(const Duration(milliseconds: 400)), '0:01');
      expect(LibellesVocal.dureeMessage(const Duration(milliseconds: 12340)), '0:12');
    });

    test('chronomètre : sur la durée maximale', () {
      expect(LibellesVocal.chronometre(const Duration(milliseconds: 5100)), '0:05 / 1:00');
      expect(LibellesVocal.chronometreLu(const Duration(milliseconds: 5100)),
          'Enregistrement en cours, 5 sur 60 secondes');
    });

    test('annonces pour lecteur d’écran : singulier et pluriel', () {
      expect(LibellesVocal.messageVocal(const Duration(milliseconds: 300)), 'Message vocal de 1 seconde');
      expect(LibellesVocal.messageVocal(const Duration(milliseconds: 1999)), 'Message vocal de 1 seconde');
      expect(LibellesVocal.messageVocal(const Duration(seconds: 12)), 'Message vocal de 12 secondes');
      expect(LibellesVocal.apercuConversation(const Duration(milliseconds: 12340)), 'Message vocal (0:12)');
    });

    test('envoi en cours : part en pourcentage arrondi, si connue', () {
      expect(LibellesVocal.envoiEnCours(null), 'Envoi du message vocal…');
      expect(LibellesVocal.envoiEnCours(0.456), 'Envoi du message vocal… 46 %');
      expect(LibellesVocal.envoiEnCours(1), 'Envoi du message vocal… 100 %');
    });
  });

  group('échecs', () {
    test('chaque échec d’enregistrement a son explication', () {
      final textes = {
        for (final echec in const <EchecEnregistrement>[
          AccesMicroRefuse(),
          MicroIndisponible(),
          EnregistrementTropCourt(),
          EnregistrementVide(),
          EnregistrementTropVolumineux(3000000),
        ])
          LibellesVocal.echecEnregistrement(echec),
      };
      expect(textes, hasLength(5));
      expect(LibellesVocal.echecEnregistrement(const AccesMicroRefuse()), contains('réglages'));
    });

    test('refus du serveur : son motif, puis ce qu’il faut faire', () {
      expect(
        LibellesVocal.echecEnvoi(const EchecEnvoiVocal(CauseEchecEnvoiVocal.refuse,
            motif: 'Le message vocal dépasse 60 secondes (durée mesurée : 61,1 s)')),
        'Le message vocal dépasse 60 secondes (durée mesurée : 61,1 s) Supprimez-le et enregistrez-en un autre.',
      );
      expect(
        LibellesVocal.echecEnvoi(const EchecEnvoiVocal(CauseEchecEnvoiVocal.refuse)),
        'Le serveur a refusé ce message vocal. Supprimez-le et enregistrez-en un autre.',
      );
      expect(
        LibellesVocal.echecEnvoi(const EchecEnvoiVocal(CauseEchecEnvoiVocal.tropVolumineux)),
        'Le message vocal dépasse 2 Mo. Supprimez-le et enregistrez-en un plus court.',
      );
    });

    test('chaque cause d’échec d’envoi et de lecture a son texte', () {
      expect({for (final c in CauseEchecEnvoiVocal.values) LibellesVocal.echecEnvoi(EchecEnvoiVocal(c))},
          hasLength(CauseEchecEnvoiVocal.values.length));
      expect({for (final e in EchecLecture.values) LibellesVocal.echecLecture(e)}, hasLength(EchecLecture.values.length));
    });
  });
}
