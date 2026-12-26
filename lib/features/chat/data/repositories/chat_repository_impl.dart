import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../domain/entities/conversation.dart';
import '../../domain/entities/message.dart';
import '../../domain/repositories/chat_repository.dart';
import '../datasources/chat_remote_datasource.dart';
import '../models/message_model.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/failure_depuis_dio.dart';

class ChatRepositoryImpl implements ChatRepository {
  final ChatRemoteDatasource _remote;
  final FlutterSecureStorage _storage;

  const ChatRepositoryImpl(this._remote, this._storage);

  @override
  Future<List<Conversation>> getConversations() async {
    final data = await _remote.getConversations();
    return data.map(_mapConversation).toList();
  }

  /// `POST /chat/conversations` : le serveur crée la conversation la première fois, la retrouve
  /// ensuite. Un échec de transport arrive en [Failure] typée (#21) : « Contacter » l'annonce selon sa
  /// nature (hors ligne, refus, introuvable…), jamais d'après le texte d'une exception.
  @override
  Future<Conversation> openConversation({
    required String prestataireId,
    String? demandeId,
  }) async {
    final Map<String, dynamic> data;
    try {
      data = await _remote.openConversation(prestataireId: prestataireId, demandeId: demandeId);
    } on DioException catch (erreur) {
      throw failureDepuisDio(erreur);
    }
    return _mapConversation(data);
  }

  @override
  Future<List<ChatMessage>> getMessages(String conversationId, {int page = 0}) async {
    final models = await _remote.getMessages(conversationId, page: page);
    return models.map((m) => m.toDomain()).toList();
  }

  @override
  Future<ChatMessage> sendMessage({
    required String conversationId,
    required String contenu,
  }) async {
    final model = await _remote.sendMessage(
      conversationId: conversationId,
      contenu: contenu,
    );
    return model.toDomain();
  }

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
      createdAt: switch (json['createdAt']) {
        // Le serveur ne renvoie pas la date d'une conversation qu'il vient de créer (#21).
        null => null,
        final String date => DateTime.parse(date),
        final autre => throw FormatException('createdAt illisible', autre),
      },
    );
  }
}
