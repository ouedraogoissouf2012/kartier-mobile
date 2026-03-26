import '../entities/conversation.dart';
import '../entities/message.dart';

abstract class ChatRepository {
  Future<List<Conversation>> getConversations();
  Future<Conversation> openConversation({
    required String prestataireId,
    String? demandeId,
  });
  Future<List<ChatMessage>> getMessages(String conversationId, {int page = 0});
  Future<ChatMessage> sendMessage({
    required String conversationId,
    required String contenu,
  });
  void connectRealtime({
    required String conversationId,
    required void Function(ChatMessage) onMessage,
  });
  void disconnect();
}
