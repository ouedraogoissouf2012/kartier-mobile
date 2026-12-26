import 'dart:async';
import 'dart:developer' as developer;
import 'dart:math';

import '../../../../core/error/echec_envoi.dart';
import '../../../../core/hors_ligne/donnees_locales.dart';
import '../../../../core/hors_ligne/planificateur.dart';
import '../entities/envoi_message.dart';
import '../entities/etat_file_envois.dart';
import '../entities/message.dart';
import '../repositories/file_envois.dart';
import 'expediteur_messages.dart';

/// File d'envoi des messages texte (#15) : un message écrit est déposé, gardé dans le coffre chiffré,
/// puis envoyé dès que le réseau le permet, dans l'ordre de dépôt, un seul à la fois.
///
/// Sans doublon, alors que le backend n'accepte aucune clé d'idempotence : seul un échec qui
/// prouve que la requête n'a pas atteint le serveur ([EnvoiNonParvenu]) est retenté d'office (après
/// un délai croissant, ou dès qu'une reprise est signalée). Un envoi au sort inconnu (réponse
/// perdue, 5xx, application tuée pendant l'envoi) passe [EtatEnvoi.nonConfirme] : il n'est jamais
/// renvoyé sans l'utilisateur, et il est confirmé s'il apparaît dans la conversation
/// ([confirmer]). Un refus du serveur (4xx) est définitif.
///
/// La mémoire fait foi pendant la session ; le disque n'est qu'une copie : un coffre en panne ne
/// fait perdre ni ne bloque aucun message (il ne survivrait simplement pas à un redémarrage).
class RelaisEnvois implements Purgeable {
  RelaisEnvois({
    required FileEnvois file,
    required ExpediteurMessages expediteur,
    required Planificateur planificateur,
    required Stream<void> Function() reprises,
    DateTime Function()? maintenant,
    String Function()? nouvelIdentifiant,
  })  : _file = file,
        _expediteur = expediteur,
        _planificateur = planificateur,
        _reprises = reprises,
        _maintenant = maintenant ?? DateTime.now,
        _nouvelIdentifiant = nouvelIdentifiant ?? _identifiantAleatoire;

  /// Délai avant un nouvel essai après [echecs] échecs consécutifs : 2 s, 4 s, 8 s… plafonné à
  /// une minute.
  static Duration delaiApres(int echecs) {
    final secondes = 2 * pow(2, max(0, echecs - 1));
    return secondes >= 60 ? const Duration(minutes: 1) : Duration(seconds: secondes.toInt());
  }

  final FileEnvois _file;
  final ExpediteurMessages _expediteur;
  final Planificateur _planificateur;
  final Stream<void> Function() _reprises;
  final DateTime Function() _maintenant;
  final String Function() _nouvelIdentifiant;

  final Map<String, EnvoiMessage> _envois = {};
  final StreamController<void> _changements = StreamController<void>.broadcast(sync: true);
  final StreamController<ChatMessage> _livres = StreamController<ChatMessage>.broadcast();

  int _dernierOrdre = 0;
  bool _demarre = false;
  Future<void>? _chargement;
  StreamSubscription<void>? _abonnementReprises;
  TachePlanifiee? _repriseDifferee;
  bool _traitementEnCours = false;
  bool _relanceDemandee = false;
  int _echecsConsecutifs = 0;
  bool _reseauIndisponible = false;

  /// Change à chaque purge ou arrêt : le résultat d'un envoi lancé avant est ignoré (rien n'est
  /// écrit ni annoncé pour une session close).
  int _epoque = 0;

  /// Recharge la file enregistrée, s'abonne aux reprises et envoie ce qui attend. Un envoi trouvé
  /// [EtatEnvoi.enCours] vient d'une application tuée pendant son envoi : son sort est inconnu, il
  /// passe [EtatEnvoi.nonConfirme].
  Future<void> demarrer() {
    if (_demarre) return _chargement ?? Future<void>.value();
    _demarre = true;
    _abonnementReprises = _reprises().listen((_) => _relancerMaintenant(), onError: (Object _) {});
    final chargement = _charger(_epoque);
    _chargement = chargement;
    return chargement;
  }

  /// Arrête la file : plus d'essai, plus d'abonnement. Les envois restent en mémoire et sur le disque ;
  /// celui qui était en vol passe non confirmé (sa réponse sera ignorée).
  Future<void> arreter() async {
    _demarre = false;
    _epoque++;
    _annulerRepriseDifferee();
    await _abonnementReprises?.cancel();
    _abonnementReprises = null;
    final enVol = [
      for (final envoi in _envois.values)
        if (envoi.etat == EtatEnvoi.enCours) envoi.copyWith(etat: EtatEnvoi.nonConfirme),
    ];
    for (final envoi in enVol) {
      _envois[envoi.idLocal] = envoi;
    }
    if (enVol.isEmpty) return;
    _signaler();
    for (final envoi in enVol) {
      await _persister(envoi, _epoque);
    }
  }

  /// Déconnexion : la file oublie tout et abandonne l'envoi en cours (sa réponse sera ignorée). Le
  /// disque est effacé ensuite avec le reste du coffre.
  @override
  Future<void> purger() async {
    _epoque++;
    _annulerRepriseDifferee();
    _envois.clear();
    _dernierOrdre = 0;
    _echecsConsecutifs = 0;
    _reseauIndisponible = false;
    _signaler();
  }

  /// La file de [conversationId] : son état courant, puis chacune de ses modifications.
  Stream<EtatFileEnvois> suivre(String conversationId) {
    StreamSubscription<void>? abonnement;
    late final StreamController<EtatFileEnvois> sortie;
    sortie = StreamController<EtatFileEnvois>(
      onListen: () {
        sortie.add(_etatDe(conversationId));
        abonnement = _changements.stream.listen((_) => sortie.add(_etatDe(conversationId)));
      },
      onCancel: () => abonnement?.cancel(),
    );
    return sortie.stream.distinct();
  }

  /// Messages de [conversationId] livrés par la file, tels que le serveur les a enregistrés. Annoncés
  /// AVANT que leur envoi ne quitte la file : l'écran ne les perd jamais de vue.
  Stream<ChatMessage> livres(String conversationId) =>
      _livres.stream.where((message) => message.conversationId == conversationId);

  /// Dépose [contenu] dans la file de [conversationId] ; il part dès que possible. [dejaVus] : mes
  /// messages de même texte déjà dans la conversation (voir [EnvoiMessage.dejaVus]).
  Future<EnvoiMessage> deposer({
    required String conversationId,
    required String contenu,
    Set<String> dejaVus = const {},
  }) async {
    // Après la file enregistrée : un nouvel envoi passe derrière les anciens.
    await _chargement;
    final envoi = EnvoiMessage(
      idLocal: _nouvelIdentifiant(),
      conversationId: conversationId,
      contenu: contenu,
      creeLe: _maintenant().toUtc(),
      ordre: ++_dernierOrdre,
      dejaVus: Set.unmodifiable(dejaVus),
    );
    _envois[envoi.idLocal] = envoi;
    _signaler();
    await _persister(envoi, _epoque);
    _relancerMaintenant();
    return envoi;
  }

  /// Renvoie un envoi non confirmé (l'utilisateur accepte le risque de doublon) ou retente tout de
  /// suite un envoi à faire. Sans effet sur un envoi en vol ou refusé.
  Future<void> renvoyer(String idLocal) async {
    final envoi = _envois[idLocal];
    if (envoi == null || !envoi.peutEtreRenvoye) return;
    if (envoi.etat != EtatEnvoi.aEnvoyer) {
      final aRenvoyer = envoi.copyWith(etat: EtatEnvoi.aEnvoyer);
      _envois[idLocal] = aRenvoyer;
      _signaler();
      await _persister(aRenvoyer, _epoque);
    }
    _relancerMaintenant();
  }

  /// Abandonne un envoi (l'utilisateur le supprime). Sans effet pendant qu'il est en vol : son sort
  /// est alors inconnu.
  Future<void> abandonner(String idLocal) async {
    final envoi = _envois[idLocal];
    if (envoi == null || !envoi.peutEtreAbandonne) return;
    _envois.remove(idLocal);
    _signaler();
    await _oublier(idLocal, _epoque);
  }

  /// Oublie les envois non confirmés dont la livraison est prouvée par la conversation relue. Les
  /// autres états sont ignorés.
  Future<void> confirmer(Set<String> idsLocaux) async {
    final confirmes = [
      for (final id in idsLocaux)
        if (_envois[id]?.etat == EtatEnvoi.nonConfirme) id,
    ];
    if (confirmes.isEmpty) return;
    confirmes.forEach(_envois.remove);
    _signaler();
    final epoque = _epoque;
    for (final id in confirmes) {
      await _oublier(id, epoque);
    }
  }

  /// Une reprise (retour du réseau, retour au premier plan, geste de l'utilisateur) : essai immédiat.
  void relancer() => _relancerMaintenant();

  Future<void> _charger(int epoque) async {
    List<EnvoiMessage> enregistres;
    try {
      enregistres = await _file.charger();
    } catch (erreur, pile) {
      _journaliser('file d’envoi illisible : démarrage à vide', erreur, pile);
      enregistres = const [];
    }
    if (epoque != _epoque) return;
    final interrompus = <EnvoiMessage>[];
    for (final enregistre in enregistres) {
      if (_envois.containsKey(enregistre.idLocal)) continue;
      final envoi = enregistre.etat == EtatEnvoi.enCours ? enregistre.copyWith(etat: EtatEnvoi.nonConfirme) : enregistre;
      if (!identical(envoi, enregistre)) interrompus.add(envoi);
      _envois[envoi.idLocal] = envoi;
      _dernierOrdre = max(_dernierOrdre, envoi.ordre);
    }
    _signaler();
    for (final envoi in interrompus) {
      await _persister(envoi, epoque);
    }
    _relancerMaintenant();
  }

  void _relancerMaintenant() {
    if (!_demarre) return;
    _annulerRepriseDifferee();
    unawaited(_traiter());
  }

  Future<void> _traiter() async {
    if (_traitementEnCours) {
      _relanceDemandee = true;
      return;
    }
    _traitementEnCours = true;
    final epoque = _epoque;
    try {
      while (_demarre && epoque == _epoque) {
        final prochain = _prochainAEnvoyer();
        if (prochain == null) break;
        if (!await _tenter(prochain, epoque)) break;
      }
    } finally {
      _traitementEnCours = false;
    }
    if (_relanceDemandee) {
      // Dépôt, renvoi ou reprise pendant un essai qui a échoué : un essai de plus, tout de suite.
      _relanceDemandee = false;
      if (_prochainAEnvoyer() != null) _relancerMaintenant();
    }
  }

  /// Un essai d'envoi. Rend `true` si la file peut passer au suivant tout de suite.
  Future<bool> _tenter(EnvoiMessage envoi, int epoque) async {
    // Écrit AVANT d'envoyer : retrouvé « en cours » au démarrage, il signale un sort inconnu.
    final enVol = envoi.copyWith(etat: EtatEnvoi.enCours);
    _envois[envoi.idLocal] = enVol;
    _signaler();
    await _persister(enVol, epoque);
    if (epoque != _epoque) return false;

    final ChatMessage livre;
    try {
      livre = await _expediteur.envoyer(conversationId: envoi.conversationId, contenu: envoi.contenu);
    } on EchecEnvoi catch (echec) {
      if (epoque != _epoque) return false;
      return _apresEchec(enVol, echec, epoque);
    } catch (erreur, pile) {
      // Défaut imprévu de l'expéditeur : la requête a pu partir.
      _journaliser('envoi interrompu par une erreur imprévue', erreur, pile);
      if (epoque != _epoque) return false;
      return _apresEchec(enVol, const EnvoiIncertain(), epoque);
    }
    if (epoque != _epoque) return false;

    _echecsConsecutifs = 0;
    _reseauIndisponible = false;
    _livres.add(livre);
    _envois.remove(envoi.idLocal);
    _signaler();
    await _oublier(envoi.idLocal, epoque);
    return true;
  }

  Future<bool> _apresEchec(EnvoiMessage enVol, EchecEnvoi echec, int epoque) async {
    switch (echec) {
      case EnvoiNonParvenu():
        _echecsConsecutifs++;
        _reseauIndisponible = true;
        await _remettre(enVol, EtatEnvoi.aEnvoyer, epoque);
        _planifierRepriseDifferee();
        return false;
      case EnvoiIncertain():
        // La requête est partie : le réseau marche, mais mal. Pause avant le suivant.
        _echecsConsecutifs++;
        _reseauIndisponible = false;
        await _remettre(enVol, EtatEnvoi.nonConfirme, epoque);
        _planifierRepriseDifferee();
        return false;
      case EnvoiRefuse(:final motif):
        await _remettre(enVol, EtatEnvoi.refuse, epoque, motif: motif);
        return true;
      case EnvoiSessionRefusee():
        // Rien ne passera avant une nouvelle connexion : pas d'essai différé, la prochaine reprise
        // (connexion, retour au premier plan, dépôt) relancera.
        await _remettre(enVol, EtatEnvoi.aEnvoyer, epoque);
        return false;
    }
  }

  Future<void> _remettre(EnvoiMessage enVol, EtatEnvoi etat, int epoque, {String? motif}) async {
    if (epoque != _epoque || !_envois.containsKey(enVol.idLocal)) return;
    final suivant = enVol.copyWith(etat: etat, motifRefus: motif);
    _envois[enVol.idLocal] = suivant;
    _signaler();
    await _persister(suivant, epoque);
  }

  void _planifierRepriseDifferee() {
    _annulerRepriseDifferee();
    if (!_demarre || _prochainAEnvoyer() == null) return;
    _repriseDifferee = _planificateur.planifier(delaiApres(_echecsConsecutifs), () {
      _repriseDifferee = null;
      unawaited(_traiter());
    });
  }

  void _annulerRepriseDifferee() {
    _repriseDifferee?.annuler();
    _repriseDifferee = null;
  }

  EnvoiMessage? _prochainAEnvoyer() {
    EnvoiMessage? prochain;
    for (final envoi in _envois.values) {
      if (envoi.etat == EtatEnvoi.aEnvoyer && (prochain == null || envoi.ordre < prochain.ordre)) prochain = envoi;
    }
    return prochain;
  }

  EtatFileEnvois _etatDe(String conversationId) => EtatFileEnvois(
        envois: List.unmodifiable(
          _envois.values.where((e) => e.conversationId == conversationId).toList()
            ..sort((a, b) => a.ordre.compareTo(b.ordre)),
        ),
        reseauIndisponible: _reseauIndisponible,
      );

  void _signaler() => _changements.add(null);

  Future<void> _persister(EnvoiMessage envoi, int epoque) async {
    if (epoque != _epoque) return;
    try {
      await _file.enregistrer(envoi);
    } catch (erreur, pile) {
      _journaliser('envoi non enregistré sur l’appareil (il reste en mémoire)', erreur, pile);
    }
  }

  Future<void> _oublier(String idLocal, int epoque) async {
    if (epoque != _epoque) return;
    try {
      await _file.retirer(idLocal);
    } catch (erreur, pile) {
      _journaliser('envoi non retiré du disque', erreur, pile);
    }
  }

  static void _journaliser(String message, Object erreur, StackTrace pile) =>
      developer.log(message, name: 'kartier.envois', level: 900, error: erreur, stackTrace: pile);

  static final Random _aleatoire = Random.secure();

  /// 128 bits tirés au hasard, en hexadécimal : unique sans coordination.
  static String _identifiantAleatoire() =>
      List.generate(16, (_) => _aleatoire.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}
