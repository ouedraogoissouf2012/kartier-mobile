import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/error/cause_echec_chargement.dart';
import '../../../../core/hors_ligne/lecture.dart';
import '../../domain/entities/etat_file_envois.dart';
import '../../domain/entities/message.dart';
import '../../domain/entities/message_en_attente.dart';
import '../../domain/repositories/chat_repository.dart';
import '../../domain/services/fusion_conversation.dart';

// --- States ---
abstract class ChatState extends Equatable {
  @override List<Object?> get props => [];
}

class ChatInitial extends ChatState {}
class ChatLoading extends ChatState {}

class ChatLoaded extends ChatState {
  /// Les messages du serveur, puis ceux que l'utilisateur a écrits et que le serveur n'a pas encore
  /// confirmés ([MessageEnAttente], #15).
  final List<ChatMessage> messages;

  /// Un message texte est en cours de dépôt dans la file d'envoi.
  final bool sending;

  /// D'où vient l'historique affiché (#15) : copie locale quand le serveur est indisponible.
  final Provenance provenance;

  ChatLoaded({required this.messages, this.sending = false, this.provenance = const DuServeur()});

  ChatLoaded copyWith({List<ChatMessage>? messages, bool? sending, Provenance? provenance}) =>
      ChatLoaded(
        messages: messages ?? this.messages,
        sending: sending ?? this.sending,
        provenance: provenance ?? this.provenance,
      );

  @override
  List<Object?> get props => [messages, sending, provenance];
}

class ChatError extends ChatState {
  final String message;
  ChatError(this.message);
  @override List<Object?> get props => [message];
}

// --- Cubit ---
class ChatCubit extends Cubit<ChatState> {
  final ChatRepository _repository;
  final String conversationId;
  final String currentUserId;

  StreamSubscription<EtatFileEnvois>? _suiviFile;
  StreamSubscription<ChatMessage>? _suiviLivres;
  EtatFileEnvois _file = const EtatFileEnvois(envois: [], reseauIndisponible: false);

  ChatCubit({
    required ChatRepository repository,
    required this.conversationId,
    required this.currentUserId,
  })  : _repository = repository,
        super(ChatInitial());

  static const messageEchec = 'Impossible de charger les messages';
  static const messageHorsLigne =
      'Pas de connexion : cette conversation n’a pas encore été enregistrée sur l’appareil';

  Future<void> loadMessages() async {
    emit(ChatLoading());
    // La file d'envoi d'abord : son état courant arrive avant l'historique, qui s'affiche donc
    // complet du premier coup (messages en attente compris).
    _suivreLaFile();
    try {
      final lecture = await _repository.getMessages(conversationId);
      if (isClosed) return;
      _afficher(serveur: lecture.donnees, provenance: lecture.provenance);
      _subscribeRealtime();
    } catch (erreur) {
      if (isClosed) return;
      emit(ChatError(
        CauseEchecChargement.depuis(erreur) == CauseEchecChargement.horsLigne ? messageHorsLigne : messageEchec,
      ));
    }
  }

  /// Relit l'historique sans quitter l'affichage (bouton « Actualiser » du mode hors ligne, #15).
  /// Les messages reçus en temps réel absents de l'historique relu sont gardés ; un échec laisse
  /// l'affichage tel quel.
  Future<void> actualiser() async {
    if (state is! ChatLoaded) return loadMessages();
    try {
      final lecture = await _repository.getMessages(conversationId);
      final courant = state;
      if (isClosed || courant is! ChatLoaded) return;
      final ids = {for (final m in lecture.donnees) m.id};
      _afficher(
        serveur: [
          ...lecture.donnees,
          for (final m in _messagesDuServeur(courant))
            if (!ids.contains(m.id)) m,
        ],
        provenance: lecture.provenance,
      );
    } catch (_) {
      // Toujours indisponible : l'écran garde sa copie et son indicateur.
    }
  }

  void _suivreLaFile() {
    _suiviFile ??= _repository.suivreEnvois(conversationId).listen((etat) {
      _file = etat;
      final courant = state;
      if (courant is ChatLoaded) _afficher(serveur: _messagesDuServeur(courant), provenance: courant.provenance);
    });
    _suiviLivres ??= _repository.messagesLivres(conversationId).listen(_integrer);
  }

  void _subscribeRealtime() {
    _repository.connectRealtime(conversationId: conversationId, onMessage: _integrer);
  }

  /// Un message du serveur (temps réel, ou livré par la file) : ajouté s'il est nouveau, à partir de
  /// l'état COURANT.
  void _integrer(ChatMessage message) {
    final courant = state;
    if (isClosed || courant is! ChatLoaded) return;
    final serveur = _messagesDuServeur(courant);
    if (serveur.any((m) => m.id == message.id)) return;
    _afficher(serveur: [...serveur, message], provenance: courant.provenance);
  }

  void _afficher({required List<ChatMessage> serveur, required Provenance provenance}) {
    if (isClosed) return;
    final fusion = fusionnerConversation(
      serveur: serveur,
      envois: _file.envois,
      moi: currentUserId,
      reseauIndisponible: _file.reseauIndisponible,
    );
    if (fusion.confirmes.isNotEmpty) unawaited(_agir(() => _repository.confirmerEnvois(fusion.confirmes)));
    final courant = state;
    emit(ChatLoaded(
      messages: fusion.messages,
      sending: courant is ChatLoaded && courant.sending,
      provenance: provenance,
    ));
  }

  /// Dépose le texte dans la file d'envoi (#15) : il s'affiche aussitôt « en attente », puis part
  /// dès que le réseau le permet.
  Future<void> sendMessage(String contenu) async {
    final current = state;
    final texte = contenu.trim();
    if (current is! ChatLoaded || texte.isEmpty) return;

    // Mes messages de même texte déjà affichés : ils ne pourront pas passer pour sa livraison.
    final dejaVus = {
      for (final m in _messagesDuServeur(current))
        if (m.auteurId == currentUserId && m.contenu == texte) m.id,
    };
    emit(current.copyWith(sending: true));
    try {
      await _repository.sendMessage(conversationId: conversationId, contenu: texte, dejaVus: dejaVus);
    } catch (erreur, pile) {
      if (!isClosed) addError(erreur, pile);
    } finally {
      final apres = state;
      if (!isClosed && apres is ChatLoaded) emit(apres.copyWith(sending: false));
    }
  }

  /// Ajoute un message que l'utilisateur vient d'envoyer par un autre canal que [sendMessage] (message
  /// vocal, #13). Même chemin qu'un message du serveur ([_integrer]) : sans effet s'il est déjà affiché
  /// (écho temps réel arrivé avant la réponse de l'envoi) ou si la conversation n'est pas chargée, et
  /// fusionné avec la file d'envoi hors ligne (#15) comme tout message du serveur.
  void ajouterMessage(ChatMessage message) => _integrer(message);

  /// Renvoie un message non confirmé : l'utilisateur, conversation relue, accepte le risque de
  /// doublon.
  Future<void> renvoyer(String idLocal) => _agir(() => _repository.renvoyer(idLocal));

  /// Supprime un message de la file d'envoi (non confirmé, ou refusé par le serveur).
  Future<void> supprimerEnvoi(String idLocal) => _agir(() => _repository.abandonnerEnvoi(idLocal));

  Future<void> _agir(Future<void> Function() action) async {
    try {
      await action();
    } catch (erreur, pile) {
      if (!isClosed) addError(erreur, pile);
    }
  }

  static List<ChatMessage> _messagesDuServeur(ChatLoaded etat) => [
        for (final m in etat.messages)
          if (m is! MessageEnAttente) m,
      ];

  @override
  Future<void> close() {
    _repository.disconnect();
    unawaited(_suiviFile?.cancel());
    unawaited(_suiviLivres?.cancel());
    return super.close();
  }
}
