import 'package:kartier_mobile/features/notifications/domain/entities/notification_recue.dart';

/// Heure de l'appareil pendant les tests de la page : samedi 26 décembre 2026, 10 h.
/// La semaine en cours commence le lundi 21 décembre.
final maintenantDeTest = DateTime(2026, 12, 26, 10);

/// Notification reçue à l'heure murale [recueA] de l'appareil (convertie en instant UTC, comme
/// les dates lues du serveur) : l'affichage attendu ne dépend pas du fuseau de la machine.
NotificationRecue notificationDeTest({
  String id = 'n-1',
  String titre = 'Devis accepté',
  String message = 'Le client a accepté votre devis pour « Réparation de fuites ».',
  bool lue = false,
  required DateTime recueA,
}) =>
    NotificationRecue(id: id, titre: titre, message: message, lue: lue, recueLe: recueA.toUtc());

/// Boîte complète, du plus récent au plus ancien : deux non lues, une rubrique de chaque sorte.
List<NotificationRecue> boiteDeReception() => [
      notificationDeTest(
        id: 'n-1',
        titre: 'Devis accepté',
        message: 'Le client a accepté votre devis pour « Réparation de fuites ».',
        recueA: DateTime(2026, 12, 26, 9, 30),
      ),
      notificationDeTest(
        id: 'n-2',
        titre: 'Paiement reçu',
        message: 'Votre paiement de 15 000 FCFA pour « Réparation de fuites » est en sécurité chez Kartier.',
        lue: true,
        recueA: DateTime(2026, 12, 26, 8, 5),
      ),
      notificationDeTest(
        id: 'n-3',
        titre: 'Nouveau devis',
        message: 'Awa Koné vous propose un devis pour « Pose de carrelage ».',
        recueA: DateTime(2026, 12, 25, 18, 45),
      ),
      notificationDeTest(
        id: 'n-4',
        titre: 'Identité vérifiée',
        message: 'Votre pièce d’identité a été validée par l’équipe Kartier.',
        lue: true,
        recueA: DateTime(2026, 12, 23, 14, 5),
      ),
      notificationDeTest(
        id: 'n-5',
        titre: 'Litige ouvert',
        message: 'Le client a signalé un problème sur « Peinture salon ».',
        lue: true,
        recueA: DateTime(2026, 12, 1, 9),
      ),
      notificationDeTest(
        id: 'n-6',
        titre: 'Évaluations révélées',
        message: 'Vous pouvez lire l’avis laissé sur « Taille de haie ».',
        lue: true,
        recueA: DateTime(2026, 11, 30, 16, 20),
      ),
      notificationDeTest(
        id: 'n-7',
        titre: 'Demande annulée',
        message: 'Demande annulée : Installation électrique.',
        lue: true,
        recueA: DateTime(2025, 12, 31, 23, 59),
      ),
    ];
