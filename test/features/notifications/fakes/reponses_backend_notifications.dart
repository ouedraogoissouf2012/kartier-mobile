// Corps de l'API des notifications calqués sur kartier-backend (main 1459202) :
// - `GET /api/v1/notifications` : liste de `NotificationResponse` {id (UUID), titre, message,
//   lue (boolean primitif : toujours présent), createdAt (LocalDateTime : sans fuseau)}, de la
//   plus récente à la plus ancienne (`findByUserIdOrderByCreatedAtDesc`), sans pagination
//   (backend #32).
// - `GET /api/v1/notifications/count` : `{"nonLues": n}` (`Map<String, Long>`).
// - `PUT /api/v1/notifications/lire-toutes` : 204, sans corps.
// - Erreurs : corps `{status, message}` du `GlobalExceptionHandler`.
// Dates : `ISO_LOCAL_DATE_TIME` de Jackson (secondes toujours écrites, fraction sans ses zéros
// finaux), à l'heure du serveur, c'est-à-dire en UTC (voir `core/network/date_serveur.dart`).

const idNotification1 = 'bbbbbbbb-0000-4000-8000-000000000001';
const idNotification2 = 'bbbbbbbb-0000-4000-8000-000000000002';
const idNotification3 = 'bbbbbbbb-0000-4000-8000-000000000003';

Map<String, dynamic> notificationBackend({
  required String id,
  String titre = 'Nouveau devis',
  String message = 'Awa Koné vous propose un devis pour « Pose de carrelage ».',
  bool lue = false,
  required String createdAt,
}) =>
    {
      'id': id,
      'titre': titre,
      'message': message,
      'lue': lue,
      'createdAt': createdAt,
    };

/// Date telle que le backend l'écrit pour [instant] : son heure UTC, sans fuseau, au format
/// de Jackson.
String dateBackend(DateTime instant) {
  final utc = instant.toUtc();
  String deux(int valeur) => valeur.toString().padLeft(2, '0');
  final base = '${utc.year.toString().padLeft(4, '0')}-${deux(utc.month)}-${deux(utc.day)}'
      'T${deux(utc.hour)}:${deux(utc.minute)}:${deux(utc.second)}';
  final microsecondes = utc.millisecond * 1000 + utc.microsecond;
  if (microsecondes == 0) return base;
  return '$base.${microsecondes.toString().padLeft(6, '0').replaceFirst(RegExp(r'0+$'), '')}';
}

Map<String, dynamic> compteurBackend(int nonLues) => {'nonLues': nonLues};

const erreurInterneBackend = {'status': 500, 'message': 'Une erreur interne est survenue'};
