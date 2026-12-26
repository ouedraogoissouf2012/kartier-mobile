import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/profile/presentation/formatage_profil.dart';

void main() {
  group('initialesDe', () {
    test('premières lettres des deux premiers mots, en majuscules', () {
      expect(FormatageProfil.initialesDe('Awa Koné'), 'AK');
      expect(FormatageProfil.initialesDe('jean marc kouadio'), 'JM');
      expect(FormatageProfil.initialesDe('Fatou'), 'F');
    });

    test('espaces superflus ignorés', () {
      expect(FormatageProfil.initialesDe('  Awa   Koné '), 'AK');
    });

    test('lettre accentuée ou composée gardée entière', () {
      expect(FormatageProfil.initialesDe('Émile Ébah'), 'ÉÉ');
      // « É » écrit E + accent combinant : un seul caractère perçu.
      expect(FormatageProfil.initialesDe('Émile'), 'É');
    });

    test('nom vide ou blanc : « ? », jamais d’exception', () {
      expect(FormatageProfil.initialesDe(''), '?');
      expect(FormatageProfil.initialesDe('   '), '?');
    });
  });

  group('note', () {
    test('au dixième, virgule décimale, moitié arrondie vers le haut', () {
      expect(FormatageProfil.note(4.25), '4,3');
      expect(FormatageProfil.note(4.5), '4,5');
      expect(FormatageProfil.note(5), '5,0');
      expect(FormatageProfil.note(3.04), '3,0');
    });
  });

  group('resumeAvis', () {
    test('note moyenne et nombre d’avis révélés', () {
      expect(FormatageProfil.resumeAvis(noteMoyenne: 4.25, nbEvaluations: 4), '4,3 · 4 avis');
      expect(FormatageProfil.resumeAvis(noteMoyenne: 5, nbEvaluations: 1), '5,0 · 1 avis');
    });

    test('aucun avis révélé (ou moyenne absente) : pas de note inventée', () {
      expect(FormatageProfil.resumeAvis(noteMoyenne: null, nbEvaluations: 0), 'Pas encore d’avis');
      expect(FormatageProfil.resumeAvis(noteMoyenne: 4, nbEvaluations: 0), 'Pas encore d’avis');
      expect(FormatageProfil.resumeAvis(noteMoyenne: null, nbEvaluations: 3), 'Pas encore d’avis');
    });
  });
}
