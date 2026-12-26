import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/cause_echec_chargement.dart';
import 'package:kartier_mobile/core/error/failures.dart';

void main() {
  group('CauseEchecChargement.depuis', () {
    test('NetworkFailure : hors ligne', () {
      expect(CauseEchecChargement.depuis(const NetworkFailure()), CauseEchecChargement.horsLigne);
    });

    test('NotFoundFailure : introuvable', () {
      expect(CauseEchecChargement.depuis(const NotFoundFailure('absent')),
          CauseEchecChargement.introuvable);
    });

    test('ServerFailure, UnauthorizedFailure : inconnue', () {
      expect(CauseEchecChargement.depuis(const ServerFailure('500')), CauseEchecChargement.inconnue);
      expect(CauseEchecChargement.depuis(const UnauthorizedFailure()), CauseEchecChargement.inconnue);
    });

    // Typées depuis #11 (400, 403, 409) : le classement des écrans existants ne change pas. Un écran
    // qui veut les distinguer le fait lui-même (revue d'une demande : 403 traité comme introuvable).
    test('ValidationFailure, ForbiddenFailure, ConflictFailure : inconnue, comme avant leur typage', () {
      expect(CauseEchecChargement.depuis(const ValidationFailure('note')), CauseEchecChargement.inconnue);
      expect(CauseEchecChargement.depuis(const ForbiddenFailure()), CauseEchecChargement.inconnue);
      expect(CauseEchecChargement.depuis(const ConflictFailure('déjà fait')), CauseEchecChargement.inconnue);
    });

    test('erreur qui n’est pas une Failure (réponse inattendue, bug) : inconnue', () {
      expect(CauseEchecChargement.depuis(const FormatException('corps HTML')),
          CauseEchecChargement.inconnue);
      expect(CauseEchecChargement.depuis(TypeError()), CauseEchecChargement.inconnue);
    });

    test('réessayer a un sens hors ligne ou sur une cause inconnue, pas pour une ressource absente', () {
      expect(CauseEchecChargement.horsLigne.peutReessayer, isTrue);
      expect(CauseEchecChargement.inconnue.peutReessayer, isTrue);
      expect(CauseEchecChargement.introuvable.peutReessayer, isFalse);
    });
  });
}
