import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../domain/entities/message.dart';
import '../../domain/repositories/chat_repository.dart';

// --- States ---
abstract class ChatState extends Equatable {
  @override List<Object?> get props => [];
}

class ChatInitial extends ChatState {}
class ChatLoading extends ChatState {}

class ChatLoaded extends ChatState {
  final List<ChatMessage> messages;
  final bool sending;

  ChatLoaded({required this.messages, this.sending = false});

  ChatLoaded copyWith({List<ChatMessage>? messages, bool? sending}) =>
      ChatLoaded(
        messages: messages ?? this.messages,
        sending: sending ?? this.sending,
      );

  @override
  List<Object?> get props => [messages, sending];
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

  ChatCubit({
    required ChatRepository repository,
    required this.conversationId,
    required this.currentUserId,
  })  : _repository = repository,
        super(ChatInitial());

  Future<void> loadMessages() async {
    emit(ChatLoading());
    try {
      final messages = await _repository.getMessages(conversationId);
      emit(ChatLoaded(messages: messages));
      _subscribeRealtime();
    } catch (e) {
      emit(ChatError('Impossible de charger les messages'));
    }
  }

  void _subscribeRealtime() {
    _repository.connectRealtime(
      conversationId: conversationId,
      onMessage: (msg) {
        final current = state;
        if (current is ChatLoaded) {
          final exists = current.messages.any((m) => m.id == msg.id);
          if (!exists) {
            emit(current.copyWith(messages: [...current.messages, msg]));
          }
        }
      },
    );
  }

  Future<void> sendMessage(String contenu) async {
    final current = state;
    if (current is! ChatLoaded || contenu.trim().isEmpty) return;

    emit(current.copyWith(sending: true));
    try {
      final msg = await _repository.sendMessage(
        conversationId: conversationId,
        contenu: contenu.trim(),
      );
      emit(current.copyWith(
        messages: [...current.messages, msg],
        sending: false,
      ));
    } catch (e) {
      emit(current.copyWith(sending: false));
    }
  }

  /// Ajoute un message que l'utilisateur vient d'envoyer par un autre canal que [sendMessage] (message
  /// vocal, #13). Part de l'état courant ; sans effet si le message est déjà affiché (écho temps réel
  /// arrivé avant la réponse de l'envoi) ou si la conversation n'est pas chargée.
  void ajouterMessage(ChatMessage message) {
    final courant = state;
    if (isClosed || courant is! ChatLoaded) return;
    if (courant.messages.any((m) => m.id == message.id)) return;
    emit(courant.copyWith(messages: [...courant.messages, message]));
  }

  @override
  Future<void> close() {
    _repository.disconnect();
    return super.close();
  }
}
