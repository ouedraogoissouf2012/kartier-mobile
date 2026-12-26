import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/revue/domain/entities/saisie_revue.dart';

// Règles de saisie d'une note, calquées sur celles du serveur (kartier-backend, `RevueDemande.valider`
// et `SubmitEvaluationRequest`) : note de 1 à 5, commentaire facultatif d'au plus 500 caractères
// une fois débarrassé de ses espaces de bord. Le serveur reste l'arbitre (400) : ces règles évitent
// seulement d'envoyer une saisie qu'il refuserait.

void main() {
  group('bornes', () {
    test('mêmes valeurs que le serveur', () {
      expect(SaisieRevue.noteMin, 1);
      expect(SaisieRevue.noteMax, 5);
      expect(SaisieRevue.commentaireLongueurMax, 500);
    });
  });

  group('erreurNote', () {
    test('note absente', () {
      expect(SaisieRevue.erreurNote(null), ErreurSaisieRevue.noteAbsente);
    });

    for (final note in [1, 2, 3, 4, 5]) {
      test('$note : acceptée', () {
        expect(SaisieRevue.erreurNote(note), isNull);
      });
    }

    for (final note in [-1, 0, 6, 10]) {
      test('$note : hors bornes', () {
        expect(SaisieRevue.erreurNote(note), ErreurSaisieRevue.noteHorsBornes);
      });
    }
  });

  group('erreurCommentaire', () {
    test('vide ou fait d’espaces : accepté (facultatif)', () {
      expect(SaisieRevue.erreurCommentaire(''), isNull);
      expect(SaisieRevue.erreurCommentaire('   \n '), isNull);
    });

    test('500 caractères : accepté ; 501 : trop long', () {
      expect(SaisieRevue.erreurCommentaire('a' * 500), isNull);
      expect(SaisieRevue.erreurCommentaire('a' * 501), ErreurSaisieRevue.commentaireTropLong);
    });

    test('compté sans ses espaces de bord, comme le serveur', () {
      expect(SaisieRevue.erreurCommentaire('  ${'a' * 500}  \n'), isNull);
      expect(SaisieRevue.erreurCommentaire(' ${'a' * 501} '), ErreurSaisieRevue.commentaireTropLong);
    });
  });

  group('valider', () {
    test('saisie conforme : note gardée, commentaire sans ses espaces de bord', () {
      final saisie = SaisieRevue.valider(note: 4, commentaire: '  Travail soigné, ponctuel.\n');

      expect(saisie, isNotNull);
      expect(saisie!.note, 4);
      expect(saisie.commentaire, 'Travail soigné, ponctuel.');
    });

    test('commentaire vide ou fait d’espaces : absent (rien n’est envoyé)', () {
      expect(SaisieRevue.valider(note: 5, commentaire: '')!.commentaire, isNull);
      expect(SaisieRevue.valider(note: 5, commentaire: ' \n\t ')!.commentaire, isNull);
    });

    test('espaces intérieurs conservés', () {
      expect(SaisieRevue.valider(note: 3, commentaire: 'Bien,  sans plus')!.commentaire, 'Bien,  sans plus');
    });

    test('bornes acceptées : 1 et 5, commentaire de 500 caractères', () {
      expect(SaisieRevue.valider(note: 1, commentaire: '')!.note, 1);
      expect(SaisieRevue.valider(note: 5, commentaire: 'a' * 500)!.commentaire, 'a' * 500);
    });

    test('saisie non conforme : aucune saisie à envoyer', () {
      expect(SaisieRevue.valider(note: null, commentaire: 'Bien'), isNull);
      expect(SaisieRevue.valider(note: 0, commentaire: ''), isNull);
      expect(SaisieRevue.valider(note: 6, commentaire: ''), isNull);
      expect(SaisieRevue.valider(note: 4, commentaire: 'a' * 501), isNull);
    });

    test('égalité par valeur', () {
      expect(SaisieRevue.valider(note: 4, commentaire: ' Bien '), SaisieRevue.valider(note: 4, commentaire: 'Bien'));
      expect(SaisieRevue.valider(note: 4, commentaire: 'Bien'), isNot(SaisieRevue.valider(note: 3, commentaire: 'Bien')));
      expect(SaisieRevue.valider(note: 4, commentaire: 'Bien'), isNot(SaisieRevue.valider(note: 4, commentaire: '')));
    });
  });
}
