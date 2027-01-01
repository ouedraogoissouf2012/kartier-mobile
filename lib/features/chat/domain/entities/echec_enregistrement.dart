import 'package:equatable/equatable.dart';

/// Pourquoi un message vocal n'a pas pu être enregistré sur l'appareil, avant tout envoi. Chaque cas
/// appelle une explication différente à l'écran.
sealed class EchecEnregistrement extends Equatable implements Exception {
  const EchecEnregistrement();

  @override
  List<Object?> get props => [];

  @override
  String toString() => runtimeType.toString();
}

/// L'utilisateur a refusé l'accès au micro : s'il l'a refusé définitivement, seuls les réglages du
/// système le rendent.
final class AccesMicroRefuse extends EchecEnregistrement {
  const AccesMicroRefuse();
}

/// Le micro n'a pas pu être ouvert (utilisé par un appel ou une autre application, encodeur absent).
final class MicroIndisponible extends EchecEnregistrement {
  const MicroIndisponible();
}

/// Moins d'une seconde : tenu pour un appui involontaire.
final class EnregistrementTropCourt extends EchecEnregistrement {
  const EnregistrementTropCourt();
}

/// Aucun son n'a été écrit (micro coupé aussitôt ouvert, fichier disparu).
final class EnregistrementVide extends EchecEnregistrement {
  const EnregistrementVide();
}

/// Le fichier dépasse la taille que le serveur accepte.
final class EnregistrementTropVolumineux extends EchecEnregistrement {
  const EnregistrementTropVolumineux(this.octets);

  final int octets;

  @override
  List<Object?> get props => [octets];

  @override
  String toString() => 'EnregistrementTropVolumineux($octets octets)';
}
