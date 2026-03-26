import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../domain/entities/conversation.dart';
import '../../domain/repositories/chat_repository.dart';

abstract class ConversationsState extends Equatable {
  @override List<Object?> get props => [];
}

class ConversationsInitial  extends ConversationsState {}
class ConversationsLoading  extends ConversationsState {}
class ConversationsError    extends ConversationsState {
  final String message;
  ConversationsError(this.message);
  @override List<Object?> get props => [message];
}

class ConversationsLoaded extends ConversationsState {
  final List<Conversation> conversations;
  ConversationsLoaded(this.conversations);
  @override List<Object?> get props => [conversations];
}

class ConversationsCubit extends Cubit<ConversationsState> {
  final ChatRepository _repository;

  ConversationsCubit(this._repository) : super(ConversationsInitial());

  Future<void> load() async {
    emit(ConversationsLoading());
    try {
      final conversations = await _repository.getConversations();
      emit(ConversationsLoaded(conversations));
    } catch (_) {
      emit(ConversationsError('Impossible de charger les conversations'));
    }
  }
}
