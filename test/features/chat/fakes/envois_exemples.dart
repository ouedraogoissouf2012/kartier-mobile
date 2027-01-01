import 'package:kartier_mobile/features/chat/domain/entities/envoi_message.dart';

/// Un envoi de la file, déposé le 26/12/2026 à 9 h UTC (+ [ordre] secondes).
EnvoiMessage envoiDeTest(
  String idLocal, {
  String conversationId = 'conv-1',
  String contenu = 'Bonjour',
  int ordre = 1,
  EtatEnvoi etat = EtatEnvoi.aEnvoyer,
  String? motifRefus,
  Set<String> dejaVus = const {},
}) =>
    EnvoiMessage(
      idLocal: idLocal,
      conversationId: conversationId,
      contenu: contenu,
      creeLe: DateTime.utc(2026, 12, 26, 9).add(Duration(seconds: ordre)),
      ordre: ordre,
      etat: etat,
      motifRefus: motifRefus,
      dejaVus: dejaVus,
    );
