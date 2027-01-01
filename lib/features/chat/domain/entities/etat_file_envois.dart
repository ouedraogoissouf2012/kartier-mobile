import 'package:equatable/equatable.dart';

import 'envoi_message.dart';

/// La file d'envoi d'une conversation, telle que l'écran l'affiche.
class EtatFileEnvois extends Equatable {
  const EtatFileEnvois({required this.envois, required this.reseauIndisponible});

  /// Envois de la conversation, dans l'ordre de dépôt.
  final List<EnvoiMessage> envois;

  /// Le dernier essai de la file n'a pas atteint le serveur.
  final bool reseauIndisponible;

  @override
  List<Object?> get props => [envois, reseauIndisponible];
}
