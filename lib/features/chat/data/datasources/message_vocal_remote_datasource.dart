import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Échanges avec `MessageVocalController` (kartier-backend #12, `/api/v1/messages/audio`). Les corps
/// sont rendus bruts : leur décodage et leur validation reviennent au modèle et au repository.
class MessageVocalRemoteDatasource {
  const MessageVocalRemoteDatasource(this._dio);

  final Dio _dio;

  static const _chemin = '/messages/audio';

  /// Durée maximale de l'envoi du formulaire : au-delà, le réseau est tenu pour coupé
  /// (`DioExceptionType.sendTimeout`). Une minute de voix pèse environ 500 Ko (AAC à 64 kbit/s), 2 Mo au
  /// plus : deux minutes couvrent une connexion EDGE.
  static const delaiEnvoi = Duration(minutes: 2);

  /// Nom et type annoncés pour la partie `audio`. Le serveur les ignore et reconnaît le format aux
  /// octets ; ils restent exacts (l'enregistreur de l'application écrit du M4A, AAC) pour les journaux
  /// et les intermédiaires.
  static const nomFichier = 'message-vocal.m4a';
  static const typeMime = 'audio/mp4';

  /// Corps de `POST /messages/audio` (201) : `MessageResponse` du message enregistré. Formulaire :
  /// champ `conversationId`, partie `audio` lue depuis [cheminFichier] (sans la charger en mémoire).
  /// Aucune durée n'est déclarée : le serveur la mesure. Un formulaire neuf est construit à chaque appel
  /// (un `FormData` ne s'envoie qu'une fois).
  Future<Object?> envoyer({
    required String conversationId,
    required String cheminFichier,
    ProgressCallback? progression,
  }) async {
    final formulaire = FormData.fromMap({
      'conversationId': conversationId,
      'audio': await MultipartFile.fromFile(
        cheminFichier,
        filename: nomFichier,
        contentType: DioMediaType.parse(typeMime),
      ),
    });
    final reponse = await _dio.post<Object?>(
      _chemin,
      data: formulaire,
      options: Options(sendTimeout: delaiEnvoi),
      onSendProgress: progression,
    );
    return reponse.data;
  }

  /// Octets de `GET` sur [cheminAudio], le chemin d'écoute que le serveur a donné
  /// (`/api/v1/messages/audio/{id}`). Le client de l'API y joint le jeton du participant : la requête
  /// ne part donc que si ce chemin désigne une ressource de l'API elle-même (voir [cheminRelatif]) ;
  /// sinon [FormatException], sans aucun échange.
  Future<Uint8List> lire(String cheminAudio) async {
    final reponse = await _dio.get<List<int>>(
      cheminRelatif(cheminAudio),
      options: Options(responseType: ResponseType.bytes),
    );
    final octets = reponse.data;
    if (octets == null) return Uint8List(0);
    return octets is Uint8List ? octets : Uint8List.fromList(octets);
  }

  /// [chemin] (absolu sur le serveur, `/api/v1/…`) ramené au client de l'API (`/…`, ajouté à son
  /// `baseUrl`). Refusé : ce qui ne commence pas par `/` (une URL `https://…`), une requête ou un
  /// fragment, tout segment vide (dont `//hôte`), `.` ou `..`, même encodé (`%2E%2E`) — Dio normalise
  /// l'URL et `..` en ferait sortir —, et ce qui ne commence pas par le chemin de l'API. Les segments sont
  /// lus sur le texte brut : `Uri.parse` retirerait lui-même les `.` et `..` d'un chemin absolu.
  String cheminRelatif(String chemin) {
    final uri = Uri.tryParse(chemin);
    if (uri == null || !chemin.startsWith('/') || uri.hasQuery || uri.hasFragment) {
      throw FormatException('chemin d’écoute refusé (pas un chemin du serveur) : $chemin');
    }
    final List<String> segments;
    try {
      segments = chemin.substring(1).split('/').map(Uri.decodeComponent).toList();
    } on ArgumentError {
      throw FormatException('chemin d’écoute refusé (encodage invalide) : $chemin');
    }
    if (segments.any((s) => s.isEmpty || s == '.' || s == '..')) {
      throw FormatException('chemin d’écoute refusé (segment invalide) : $chemin');
    }
    final base = Uri.parse(_dio.options.baseUrl).pathSegments.where((s) => s.isNotEmpty).toList();
    final dansLApi = segments.length > base.length &&
        Iterable<int>.generate(base.length).every((i) => segments[i] == base[i]);
    if (!dansLApi) throw FormatException('chemin d’écoute refusé (hors de l’API) : $chemin');
    return Uri(pathSegments: ['', ...segments.sublist(base.length)]).path;
  }
}
