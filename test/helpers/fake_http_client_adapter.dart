import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:kartier_mobile/core/configuration/configuration_serveur.dart';
import 'package:kartier_mobile/core/configuration/mode_compilation.dart';

import 'erreurs_reseau.dart';

/// Substitut en mémoire du transport HTTP de Dio.
///
/// Les datasources et repositories testés tournent avec leur vrai code (Dio,
/// sérialisation, `validateStatus`, intercepteurs) : seul l'échange réseau est
/// remplacé. Chaque requête est enregistrée dans [requetes] ; une requête sans
/// réponse programmée échoue, pour qu'un appel imprévu ne passe pas inaperçu.
class FakeHttpClientAdapter implements HttpClientAdapter {
  final List<RequestOptions> requetes = [];
  final Map<String, _ReponseProgrammee> _reponses = {};
  final Map<RequestOptions, Uint8List> _corps = {};

  /// Octets du corps de [requete], tels que Dio les a émis (formulaire multipart encodé, JSON…) ;
  /// vide si la requête n'avait pas de corps. Le flux est lu jusqu'au bout, comme le ferait le
  /// réseau : la progression d'envoi de Dio (`onSendProgress`) est donc réellement appelée.
  Uint8List corpsDe(RequestOptions requete) => _corps[requete] ?? Uint8List(0);

  /// Programme la réponse à `methode chemin` (chemin relatif à `baseUrl`).
  void repondre(String methode, String chemin, {int statut = 200, Object? corps}) {
    _reponses[_cle(methode, chemin)] = _ReponseProgrammee(statut: statut, corps: corps);
  }

  /// Programme une réponse réellement vide (ni corps ni `Content-Type`), comme un 204 de Spring.
  void repondreSansCorps(String methode, String chemin, {int statut = 204}) {
    _reponses[_cle(methode, chemin)] = _ReponseProgrammee.sansCorps(statut: statut);
  }

  /// Programme une réponse binaire (fichier audio…) : [octets] exacts, avec leur `Content-Type`.
  void repondreOctets(String methode, String chemin, List<int> octets, {int statut = 200, String typeContenu = 'application/octet-stream'}) {
    _reponses[_cle(methode, chemin)] =
        _ReponseProgrammee.octets(statut: statut, octets: Uint8List.fromList(octets), typeContenu: typeContenu);
  }

  /// Simule une absence de réseau pour `methode chemin`.
  void couperReseau(String methode, String chemin) {
    _reponses[_cle(methode, chemin)] = const _ReponseProgrammee.horsLigne();
  }

  /// Dernière requête reçue pour `methode chemin`.
  RequestOptions derniere(String methode, String chemin) => requetes.lastWhere(
        (r) => r.method == methode && r.path == chemin,
        orElse: () => throw StateError('Aucune requête $methode $chemin'),
      );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requetes.add(options);
    if (requestStream != null) {
      final octets = BytesBuilder(copy: false);
      await requestStream.forEach(octets.add);
      _corps[options] = octets.takeBytes();
    }
    final reponse = _reponses[_cle(options.method, options.path)];
    if (reponse == null) {
      throw StateError('Requête non programmée : ${options.method} ${options.path}');
    }
    if (reponse.horsLigne) throw erreurHorsLigne(options);
    if (reponse.sansCorps) return ResponseBody.fromString('', reponse.statut);
    final octets = reponse.octets;
    if (octets != null) {
      return ResponseBody.fromBytes(
        octets,
        reponse.statut,
        headers: {
          Headers.contentTypeHeader: [reponse.typeContenu!],
          Headers.contentLengthHeader: ['${octets.length}'],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode(reponse.corps),
      reponse.statut,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}

  static String _cle(String methode, String chemin) => '$methode $chemin';
}

class _ReponseProgrammee {
  final int statut;
  final Object? corps;
  final bool horsLigne;
  final bool sansCorps;
  final Uint8List? octets;
  final String? typeContenu;

  const _ReponseProgrammee({required this.statut, this.corps})
      : horsLigne = false,
        sansCorps = false,
        octets = null,
        typeContenu = null;

  const _ReponseProgrammee.sansCorps({required this.statut})
      : corps = null,
        horsLigne = false,
        sansCorps = true,
        octets = null,
        typeContenu = null;

  const _ReponseProgrammee.octets({required this.statut, required Uint8List this.octets, required String this.typeContenu})
      : corps = null,
        horsLigne = false,
        sansCorps = false;

  const _ReponseProgrammee.horsLigne()
      : statut = 0,
        corps = null,
        horsLigne = true,
        sansCorps = false,
        octets = null,
        typeContenu = null;
}

/// Un client Dio configuré comme celui d'`ApiClient` (baseUrl) mais branché sur
/// [adaptateur] : aucune requête ne quitte le processus de test.
Dio dioDeTest(FakeHttpClientAdapter adaptateur) =>
    Dio(BaseOptions(baseUrl: configurationDeTest.urlApi.toString()))..httpClientAdapter = adaptateur;

/// Adresse du serveur des tests (`http://kartier.test`, développement) : celle de [dioDeTest], pour les classes qui
/// demandent la configuration du serveur (`ApiClient`, `ChatRemoteDatasource`, #22).
final ConfigurationServeur configurationDeTest =
    ConfigurationServeur.depuis('http://kartier.test', mode: ModeCompilation.debug);
