import 'package:flutter/foundation.dart';

import 'configuration_serveur_invalide.dart';
import 'hote_reseau_local.dart';
import 'mode_compilation.dart';

/// Constante de compilation qui porte l'adresse du serveur Kartier : `--dart-define=KARTIER_URL_SERVEUR=<url>`, ou
/// une clé d'un fichier passé par `--dart-define-from-file` (README, « Configuration du serveur »).
const String cleUrlServeur = 'KARTIER_URL_SERVEUR';

/// Chemins que l'application ajoute à la racine du serveur, fixés par le backend : `@RequestMapping("/api/v1/…")`
/// des contrôleurs, et `registry.addEndpoint("/ws").withSockJS()` de `WebSocketConfig`.
const _cheminApi = ['api', 'v1'];
const _cheminTempsReel = ['ws'];

const _remede = 'Fournir la racine du serveur à la compilation : --dart-define=$cleUrlServeur=<url> ou '
    '--dart-define-from-file=config/environnements/<fichier>.json (README, « Configuration du serveur »).';

final _espace = RegExp(r'\s');

/// Segment `.` ou `..` dans le texte fourni (`Uri.parse` les retirerait sans rien dire).
final _segmentPoint = RegExp(r'(?<!/)/\.{1,2}(?=/|$)');

/// Identifiants d'une adresse (`nom:secret@`), masqués dans tout message.
final _identifiants = RegExp(r'(?<=://)[^/?#@]*@');

/// Adresses du serveur Kartier pour cette compilation (#22).
///
/// Seule source de vérité : l'API REST et la connexion temps réel (STOMP sur SockJS) dérivent de la même racine, donc
/// du même hôte et du même schéma. Ne se construit que par [depuis] : une instance est toujours une adresse validée
/// pour son mode de compilation (HTTPS et hôte public en production).
@immutable
class ConfigurationServeur {
  const ConfigurationServeur._(this.urlServeur);

  /// Racine du serveur : schéma, hôte, port éventuel et préfixe de chemin éventuel (mandataire inverse), sans barre
  /// finale.
  final Uri urlServeur;

  /// Racine de l'API REST (`<racine>/api/v1`) : `baseUrl` du client HTTP.
  Uri get urlApi => _sous(_cheminApi);

  /// Point d'entrée STOMP sur SockJS (`<racine>/ws`), en http(s) comme l'API : le client SockJS en dérive lui-même
  /// l'adresse de transport (`wss://…/ws/<serveur>/<session>/websocket` depuis https, `ws://…` depuis http).
  Uri get urlTempsReel => _sous(_cheminTempsReel);

  Uri _sous(List<String> chemin) => urlServeur.replace(pathSegments: [...urlServeur.pathSegments, ...chemin]);

  /// La configuration de CETTE compilation : la constante [cleUrlServeur], validée pour le mode réel.
  static ConfigurationServeur deCetteCompilation() =>
      depuis(const String.fromEnvironment(cleUrlServeur), mode: ModeCompilation.courant);

  /// Valide [valeur] pour [mode].
  ///
  /// Lève [ConfigurationServeurInvalide] (motif, et un message qui dit quoi corriger) : jamais d'adresse par défaut,
  /// jamais de correction silencieuse, hormis une barre oblique finale unique, retirée.
  static ConfigurationServeur depuis(String? valeur, {required ModeCompilation mode}) {
    final brute = valeur ?? '';
    if (brute.trim().isEmpty) {
      throw const ConfigurationServeurInvalide(
        MotifConfigurationInvalide.absente,
        '$cleUrlServeur absente : l’application n’a aucune adresse de serveur par défaut. $_remede',
      );
    }
    final affichee = brute.replaceFirst(_identifiants, '***@');
    Never refus(MotifConfigurationInvalide motif, String raison) => throw ConfigurationServeurInvalide(
          motif,
          '$cleUrlServeur « $affichee » : $raison. $_remede',
          valeur: affichee,
        );

    if (_espace.hasMatch(brute)) {
      refus(MotifConfigurationInvalide.malformee, 'contient une espace ou un saut de ligne');
    }
    final uri = Uri.tryParse(brute);
    if (uri == null) refus(MotifConfigurationInvalide.malformee, 'adresse illisible');
    if (!uri.isScheme('https') && !uri.isScheme('http')) {
      refus(MotifConfigurationInvalide.schemaNonAutorise,
          'doit commencer par https:// (http:// toléré en développement seulement) ; l’adresse du temps réel en est '
          'déduite');
    }
    if (uri.host.isEmpty) refus(MotifConfigurationInvalide.hoteManquant, 'aucun hôte');
    if (uri.userInfo.isNotEmpty) {
      refus(MotifConfigurationInvalide.identifiantsDansUrl,
          'identifiants interdits dans l’adresse (ils finiraient dans les journaux)');
    }
    if (uri.hasQuery || uri.hasFragment) {
      refus(MotifConfigurationInvalide.requeteOuFragment, 'ni requête (?…) ni fragment (#…) : la racine du serveur seule');
    }
    if (uri.hasPort && (uri.port < 1 || uri.port > 65535)) {
      refus(MotifConfigurationInvalide.portInvalide, 'port ${uri.port} hors de 1 à 65535');
    }
    final segments = [...uri.pathSegments];
    if (segments.isNotEmpty && segments.last.isEmpty) segments.removeLast();
    if (segments.any((segment) => segment.isEmpty) || _segmentPoint.hasMatch(brute)) {
      refus(MotifConfigurationInvalide.cheminInvalide, 'chemin invalide (barre oblique doublée, « . » ou « .. »)');
    }
    if (_finitPar(segments, _cheminApi) || _finitPar(segments, _cheminTempsReel)) {
      refus(MotifConfigurationInvalide.cheminDeLApi,
          'donner la racine du serveur, sans /api/v1 ni /ws : l’application les ajoute elle-même');
    }
    if (!mode.accepteHttpEnClair && !uri.isScheme('https')) {
      refus(MotifConfigurationInvalide.httpEnClairEnProduction,
          'une version de production n’accepte que https:// (en http, le jeton de session et les messages '
          'circuleraient en clair)');
    }
    if (!mode.accepteHoteDeReseauLocal && estHoteDeReseauLocal(uri.host)) {
      refus(MotifConfigurationInvalide.hoteDeReseauLocalEnProduction,
          'hôte « ${uri.host} » du poste de développement ou d’un réseau local, injoignable depuis le téléphone d’un '
          'utilisateur : une version de production vise le serveur public');
    }
    return ConfigurationServeur._(uri.replace(pathSegments: segments));
  }

  static bool _finitPar(List<String> segments, List<String> fin) =>
      segments.length >= fin.length &&
      listEquals(segments.sublist(segments.length - fin.length), fin);

  @override
  bool operator ==(Object other) => other is ConfigurationServeur && other.urlServeur == urlServeur;

  @override
  int get hashCode => urlServeur.hashCode;

  @override
  String toString() => 'ConfigurationServeur($urlServeur)';
}
