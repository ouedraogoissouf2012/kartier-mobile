import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/network/date_serveur.dart';

// Formes réellement produites par le backend (Jackson, `ISO_LOCAL_DATE_TIME`), telles que ses
// propres tests les affirment : `ChatControllerTest` ("2026-12-25T10:15:30.123456"),
// `AdminKycControllerTest` ("2026-12-24T10:15:30"), `AdminAnalyticsControllerTest`
// ("2026-10-01T00:00:00").
//
// `DateTime ==` compare l'instant ET le drapeau UTC : chaque attente `DateTime.utc(...)` vérifie
// donc aussi que la date rendue est en UTC, quel que soit le fuseau de la machine de test.

void main() {
  group('date sans fuseau (LocalDateTime du backend) : lue comme UTC', () {
    test('avec microsecondes (date relue en base)', () {
      expect(dateDuServeur('2026-12-25T10:15:30.123456'), DateTime.utc(2026, 12, 25, 10, 15, 30, 123, 456));
    });

    test('sans fraction de seconde', () {
      expect(dateDuServeur('2026-12-24T10:15:30'), DateTime.utc(2026, 12, 24, 10, 15, 30));
    });

    test('minuit pile', () {
      expect(dateDuServeur('2026-10-01T00:00:00'), DateTime.utc(2026, 10, 1));
    });

    test('fraction raccourcie par Jackson (zéros finaux retirés)', () {
      expect(dateDuServeur('2026-12-25T10:15:30.1'), DateTime.utc(2026, 12, 25, 10, 15, 30, 100));
      expect(dateDuServeur('2026-12-25T10:15:30.12345'), DateTime.utc(2026, 12, 25, 10, 15, 30, 123, 450));
    });

    test('nanosecondes Java : tronquées à la microseconde', () {
      expect(dateDuServeur('2026-12-25T10:15:30.123456789'), DateTime.utc(2026, 12, 25, 10, 15, 30, 123, 456));
    });

    test('29 février d’une année bissextile', () {
      expect(dateDuServeur('2028-02-29T12:00:00'), DateTime.utc(2028, 2, 29, 12));
    });
  });

  group('date avec fuseau (si le backend en publie un) : instant respecté, rendu en UTC', () {
    test('« Z »', () {
      expect(dateDuServeur('2026-12-25T10:15:30Z'), DateTime.utc(2026, 12, 25, 10, 15, 30));
    });

    test('décalage positif', () {
      expect(dateDuServeur('2026-12-25T10:15:30+01:00'), DateTime.utc(2026, 12, 25, 9, 15, 30));
    });

    test('décalage négatif, avec minutes, qui change le jour', () {
      expect(dateDuServeur('2026-12-25T22:15:30.5-05:30'), DateTime.utc(2026, 12, 26, 3, 45, 30, 500));
    });

    test('décalage nul', () {
      expect(dateDuServeur('2026-12-25T10:15:30+00:00'), DateTime.utc(2026, 12, 25, 10, 15, 30));
    });
  });

  group('refus (FormatException) : jamais une date inventée ni « normalisée »', () {
    final refus = <String, Object?>{
      'absente': null,
      'nombre (horodatage)': 1766658930,
      'tableau (dates Jackson en nombres)': [2026, 12, 25, 10, 15, 30],
      'texte vide': '',
      'texte libre': 'hier',
      'date seule': '2026-12-25',
      'sans secondes': '2026-12-25T10:15',
      'séparateur espace': '2026-12-25 10:15:30',
      'espaces autour': ' 2026-12-25T10:15:30 ',
      'fraction vide': '2026-12-25T10:15:30.',
      '30 février': '2026-02-30T10:00:00',
      '29 février d’une année non bissextile': '2026-02-29T10:00:00',
      'mois 13': '2026-13-01T10:00:00',
      'mois 0': '2026-00-10T10:00:00',
      'jour 0': '2026-12-00T10:00:00',
      'heure 24': '2026-12-25T24:00:00',
      'minute 60': '2026-12-25T10:60:00',
      'seconde 60': '2026-12-25T10:15:60',
      'fuseau incomplet': '2026-12-25T10:15:30+1',
      'fuseau au-delà de 18 h': '2026-12-25T10:15:30+19:00',
      'minutes de fuseau au-delà de 59': '2026-12-25T10:15:30+01:60',
    };
    for (final MapEntry(key: nom, value: brut) in refus.entries) {
      test(nom, () => expect(() => dateDuServeur(brut), throwsFormatException));
    }
  });
}
