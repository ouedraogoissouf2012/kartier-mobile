import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../../core/hors_ligne/lecteur_avec_cache.dart';
import '../../../../core/hors_ligne/lecture.dart';
import '../../domain/entities/conversation.dart';
import '../../domain/entities/etat_file_envois.dart';
import '../../domain/entities/message.dart';
import '../../domain/repositories/chat_repository.dart';
import '../../domain/services/relais_envois.dart';
import '../datasources/chat_remote_datasource.dart';
import '../models/message_model.dart';
import '../../../../core/constants/app_constants.dart';

class ChatRepositoryImpl implements ChatRepository {
  final ChatRemoteDatasource _remote;
  final FlutterSecureStorage _storage;
  final LecteurAvecCache _lecteur;
  final RelaisEnvois _relais;

  const ChatRepositoryImpl(
    this._remote,
    this._storage, {
    required LecteurAvecCache lecteur,
    required RelaisEnvois relais,
  })  : _lecteur = lecteur,
        _relais = relais;

  /// Clés des copies locales (#15) : noms logiques, sans donnée personnelle.
  static const cleConversations = 'chat.conversations';
  static String cleMessages(String conversationId, int page) => 'chat.messages.$conversationId.p$page';

  @override
  Future<Lecture<List<Conversation>>> getConversations() => _lecteur.lire(
        cle: cleConversations,
        serveur: _remote.getConversations,
        decoder: (json) => [for (final e in json as List) _mapConversation(e as Map<String, dynamic>)],
      );

  @override
  Future<Conversation> openConversation({
    required String prestataireId,
    String? demandeId,
  }) async {
    final data = await _remote.openConversation(
      prestataireId: prestataireId,
      demandeId: demandeId,
    );
    return _mapConversation(data);
  }

  @override
  Future<Lecture<List<ChatMessage>>> getMessages(String conversationId, {int page = 0}) => _lecteur.lire(
        cle: cleMessages(conversationId, page),
        serveur: () => _remote.getMessages(conversationId, page: page),
        decoder: (json) => [
          for (final e in json as List) MessageModel.fromJson(e as Map<String, dynamic>).toDomain(),
        ],
      );

  @override
  Future<void> sendMessage({
    required String conversationId,
    required String contenu,
    Set<String> dejaVus = const {},
  }) =>
      _relais.deposer(conversationId: conversationId, contenu: contenu, dejaVus: dejaVus);

  @override
  Stream<EtatFileEnvois> suivreEnvois(String conversationId) => _relais.suivre(conversationId);

  @override
  Stream<ChatMessage> messagesLivres(String conversationId) => _relais.livres(conversationId);

  @override
  Future<void> renvoyer(String idLocal) => _relais.renvoyer(idLocal);

  @override
  Future<void> abandonnerEnvoi(String idLocal) => _relais.abandonner(idLocal);

  @override
  Future<void> confirmerEnvois(Set<String> idsLocaux) => _relais.confirmer(idsLocaux);

  @override
  void connectRealtime({
    required String conversationId,
    required void Function(ChatMessage) onMessage,
  }) async {
    final token = await _storage.read(key: AppConstants.tokenKey) ?? '';
    _remote.connectToConversation(
      conversationId: conversationId,
      token: token,
      onMessage: (model) => onMessage(model.toDomain()),
    );
  }

  @override
  void disconnect() => _remote.disconnect();

  Conversation _mapConversation(Map<String, dynamic> json) {
    final dernierMsg = json['dernierMessage'];
    return Conversation(
      id: json['id'] as String,
      clientId: json['clientId'] as String,
      clientNom: json['clientNom'] as String? ?? '',
      prestataireId: json['prestataireId'] as String,
      prestataireNom: json['prestataireNom'] as String? ?? '',
      demandeId: json['demandeId'] as String?,
      dernierMessage: dernierMsg != null
          ? MessageModel.fromJson(dernierMsg as Map<String, dynamic>).toDomain()
          : null,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
