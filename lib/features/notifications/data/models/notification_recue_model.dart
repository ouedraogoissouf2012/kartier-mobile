import '../../../../core/network/date_serveur.dart';
import '../../domain/entities/notification_recue.dart';

/// Décodage de la liste de `NotificationResponse` (kartier-backend, `GET /notifications`).
///
/// La réponse est validée plutôt que lue par transtypages : une notification n'est jamais
/// inventée ni complétée par défaut (un « lue » absent n'est pas deviné). Toute anomalie lève une
/// [FormatException], que le repository traduit en échec : une liste illisible est présentée
/// comme un échec, jamais comme une boîte vide.
///
/// Seule tolérance : un champ inconnu (un type de notification ajouté plus tard au serveur) est
/// ignoré.
abstract final class NotificationRecueModel {
  static List<NotificationRecue> listeDepuisJson(Object? corps) {
    if (corps is! List) throw const FormatException('notifications : liste attendue');
    final notifications = [for (final element in corps) depuisJson(element)];
    final identifiants = <String>{};
    for (final notification in notifications) {
      if (!identifiants.add(notification.id)) {
        throw FormatException('notification ${notification.id} présente deux fois');
      }
    }
    return notifications;
  }

  static NotificationRecue depuisJson(Object? corps) {
    if (corps is! Map<String, dynamic>) throw const FormatException('notification : objet JSON attendu');
    final id = corps['id'];
    if (id is! String || id.isEmpty) throw FormatException('identifiant de notification invalide : $id');
    return NotificationRecue(
      id: id,
      titre: _texte(corps['titre'], 'titre de $id'),
      message: _texte(corps['message'], 'message de $id'),
      lue: _booleen(corps['lue'], '« lue » de $id'),
      recueLe: dateDuServeur(corps['createdAt']),
    );
  }

  static String _texte(Object? brut, String nom) {
    if (brut is String) return brut;
    throw FormatException('$nom : texte attendu, reçu $brut');
  }

  static bool _booleen(Object? brut, String nom) {
    if (brut is bool) return brut;
    throw FormatException('$nom : booléen attendu, reçu $brut');
  }
}
