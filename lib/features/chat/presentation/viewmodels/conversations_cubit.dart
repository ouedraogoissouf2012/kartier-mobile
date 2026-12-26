import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/error/cause_echec_chargement.dart';
import '../../../../core/hors_ligne/lecture.dart';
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

  /// D'où vient la liste (#15) : copie locale quand le serveur est indisponible.
  final Provenance provenance;

  ConversationsLoaded(this.conversations, {this.provenance = const DuServeur()});
  @override List<Object?> get props => [conversations, provenance];
}

class ConversationsCubit extends Cubit<ConversationsState> {
  final ChatRepository _repository;

  ConversationsCubit(this._repository) : super(ConversationsInitial());

  static const messageEchec = 'Impossible de charger les conversations';
  static const messageHorsLigne = 'Pas de connexion : aucune conversation enregistrée sur l’appareil';

  Future<void> load() async {
    emit(ConversationsLoading());
    try {
      final lecture = await _repository.getConversations();
      if (isClosed) return;
      emit(ConversationsLoaded(lecture.donnees, provenance: lecture.provenance));
    } catch (erreur) {
      if (isClosed) return;
      emit(ConversationsError(
        CauseEchecChargement.depuis(erreur) == CauseEchecChargement.horsLigne ? messageHorsLigne : messageEchec,
      ));
    }
  }
}
