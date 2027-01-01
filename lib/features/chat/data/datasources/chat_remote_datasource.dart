import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:stomp_dart_client/stomp.dart';
import 'package:stomp_dart_client/stomp_config.dart';
import '../../../../core/configuration/configuration_serveur.dart';
import '../models/message_model.dart';

class ChatRemoteDatasource {
  final Dio _dio;
  final ConfigurationServeur _configuration;
  StompClient? _stompClient;

  /// [configuration] : adresse du serveur de cette compilation, d'où dérive le point STOMP (#22).
  ChatRemoteDatasource(this._dio, {required ConfigurationServeur configuration}) : _configuration = configuration;

  // ---- REST ----

  /// Corps JSON de l'historique (liste de `MessageResponse`), tel que reçu : le dépôt le garde
  /// en copie locale avant de le décoder (#15).
  Future<Object?> getMessages(String conversationId, {int page = 0}) async {
    final res = await _dio.get(
      '/chat/conversations/$conversationId/messages',
      queryParameters: {'page': page, 'size': 50},
    );
    return res.data;
  }

  Future<MessageModel> sendMessage({
    required String conversationId,
    required String contenu,
  }) async {
    final res = await _dio.post('/chat/messages', data: {
      'conversationId': conversationId,
      'contenu': contenu,
    });
    return MessageModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> openConversation({
    required String prestataireId,
    String? demandeId,
  }) async {
    final params = <String, dynamic>{'prestataireId': prestataireId};
    if (demandeId != null) params['demandeId'] = demandeId;

    final res = await _dio.post(
      '/chat/conversations',
      queryParameters: params,
    );
    return res.data as Map<String, dynamic>;
  }

  /// Corps JSON de mes conversations (liste de `ConversationResponse`), tel que reçu (#15).
  Future<Object?> getConversations() async {
    final res = await _dio.get('/chat/conversations');
    return res.data;
  }

  // ---- WebSocket STOMP ----

  void connectToConversation({
    required String conversationId,
    required String token,
    required void Function(MessageModel) onMessage,
    void Function()? onConnected,
  }) {
    _stompClient = StompClient(
      config: StompConfig.SockJS(
        url: _configuration.urlTempsReel.toString(),
        onConnect: (frame) {
          onConnected?.call();
          _stompClient!.subscribe(
            destination: '/topic/conversation.$conversationId',
            callback: (frame) {
              if (frame.body == null) return;
              final json = jsonDecode(frame.body!) as Map<String, dynamic>;
              onMessage(MessageModel.fromJson(json));
            },
          );
        },
        stompConnectHeaders: {'Authorization': 'Bearer $token'},
        webSocketConnectHeaders: {'Authorization': 'Bearer $token'},
        onDisconnect: (_) {},
        onStompError: (_) {},
        onWebSocketError: (_) {},
      ),
    );
    _stompClient!.activate();
  }

  void disconnect() {
    _stompClient?.deactivate();
    _stompClient = null;
  }
}
