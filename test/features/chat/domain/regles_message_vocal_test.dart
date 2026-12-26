import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/chat/domain/entities/echec_enregistrement.dart';
import 'package:kartier_mobile/features/chat/domain/entities/regles_message_vocal.dart';

void main() {
  group('bornes alignées sur le serveur (kartier-backend #12, EnregistrementVocal)', () {
    test('60 s annoncées, 2 Mio', () {
      expect(ReglesMessageVocal.dureeMax, const Duration(seconds: 60));
      expect(ReglesMessageVocal.tailleMaxOctets, 2 * 1024 * 1024);
    });

    test('durée minimale : une seconde', () {
      expect(ReglesMessageVocal.dureeMin, const Duration(seconds: 1));
    });
  });

  group('controler', () {
    const uneSeconde = Duration(seconds: 1);

    test('enregistrement ordinaire : accepté', () {
      expect(ReglesMessageVocal.controler(duree: const Duration(seconds: 12), taille: 96000), isNull);
    });

    test('exactement une seconde : acceptée (borne incluse)', () {
      expect(ReglesMessageVocal.controler(duree: uneSeconde, taille: 8000), isNull);
    });

    test('juste sous une seconde : trop court', () {
      expect(
        ReglesMessageVocal.controler(duree: const Duration(milliseconds: 999), taille: 8000),
        const EnregistrementTropCourt(),
      );
    });

    test('exactement 2 Mio : acceptés (borne incluse, comme le serveur)', () {
      expect(ReglesMessageVocal.controler(duree: uneSeconde, taille: 2 * 1024 * 1024), isNull);
    });

    test('un octet de plus que 2 Mio : trop volumineux, avec la taille', () {
      expect(
        ReglesMessageVocal.controler(duree: uneSeconde, taille: 2 * 1024 * 1024 + 1),
        const EnregistrementTropVolumineux(2 * 1024 * 1024 + 1),
      );
    });

    test('fichier vide : vide, avant toute autre règle', () {
      expect(ReglesMessageVocal.controler(duree: Duration.zero, taille: 0), const EnregistrementVide());
      expect(ReglesMessageVocal.controler(duree: const Duration(seconds: 5), taille: 0), const EnregistrementVide());
    });

    test('taille négative (fichier absent) : vide', () {
      expect(ReglesMessageVocal.controler(duree: const Duration(seconds: 5), taille: -1), const EnregistrementVide());
    });

    test('trop court ET trop volumineux : trop court l’emporte (appui involontaire)', () {
      expect(
        ReglesMessageVocal.controler(duree: const Duration(milliseconds: 300), taille: 3 * 1024 * 1024),
        const EnregistrementTropCourt(),
      );
    });
  });

  group('EchecEnregistrement', () {
    test('comparé par valeur', () {
      expect(const EnregistrementTropVolumineux(10), const EnregistrementTropVolumineux(10));
      expect(const EnregistrementTropVolumineux(10), isNot(const EnregistrementTropVolumineux(11)));
      expect(const AccesMicroRefuse(), const AccesMicroRefuse());
      expect(const AccesMicroRefuse(), isNot(const MicroIndisponible()));
    });

    test('lisible dans les journaux', () {
      expect(const EnregistrementTropVolumineux(10).toString(), 'EnregistrementTropVolumineux(10 octets)');
      expect(const MicroIndisponible().toString(), 'MicroIndisponible');
    });
  });
}
