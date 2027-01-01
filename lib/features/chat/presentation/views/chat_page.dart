import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kartier_mobile/main.dart'; // KColors
import '../viewmodels/chat_cubit.dart';
import '../viewmodels/enregistrement_vocal_cubit.dart';
import '../viewmodels/lecture_vocale_cubit.dart';
import '../widgets/indicateur_connexion_chat.dart';
import '../widgets/message_bubble.dart';
import '../widgets/zone_saisie_chat.dart';

/// Une conversation : ses messages (texte et vocaux) et la zone de saisie.
///
/// Fournis par la route : [ChatCubit], [EnregistrementVocalCubit] et [LectureVocaleCubit] (un seul son
/// à la fois dans la conversation).
class ChatPage extends StatefulWidget {
  final String conversationId;
  final String interlocuteurNom;
  final String currentUserId;

  const ChatPage({
    super.key,
    required this.conversationId,
    required this.interlocuteurNom,
    required this.currentUserId,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  late final AppLifecycleListener _cycleDeVie;

  @override
  void initState() {
    super.initState();
    context.read<ChatCubit>().loadMessages();
    _cycleDeVie = AppLifecycleListener(onHide: _passerEnArrierePlan);
  }

  @override
  void dispose() {
    _cycleDeVie.dispose();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// L'application n'est plus visible : Android coupe alors le micro des applications en arrière-plan.
  /// L'enregistrement s'arrête (il reste à écouter et envoyer) et la lecture se met en pause.
  void _passerEnArrierePlan() {
    context.read<EnregistrementVocalCubit>().arreter();
    context.read<LectureVocaleCubit>().mettreEnPause();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    context.read<ChatCubit>().sendMessage(text);
  }

  Future<void> _envoyerVocal() async {
    final chat = context.read<ChatCubit>();
    final resultat = await context.read<EnregistrementVocalCubit>().envoyer();
    if (resultat case EnvoiVocalReussi(:final message)) chat.ajouterMessage(message);
  }

  /// Un seul son à la fois : le micro n'enregistre pas un message en train d'être joué, et l'aperçu
  /// d'un enregistrement envoyé ou supprimé s'arrête avec lui.
  void _coordonnerLecture(BuildContext context, EtatEnregistrementVocal etat) {
    final lecture = context.read<LectureVocaleCubit>();
    switch (etat) {
      case DemandeMicro() || EnregistrementEnCours():
        lecture.arreter();
      case EnregistrementInactif() || EnvoiVocalEnCours():
        lecture.arreterApercu();
      case EnregistrementPret():
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.interlocuteurNom,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            // Hors ligne (#15) : d'où viennent les messages affichés. Remplace « En ligne », écrit
            // en dur, qui ne reposait sur aucune présence réelle.
            const IndicateurConnexionChat(),
          ],
        ),
        actions: const [BoutonActualiserChat()],
      ),
      body: BlocListener<EnregistrementVocalCubit, EtatEnregistrementVocal>(
        listenWhen: (avant, apres) => avant.runtimeType != apres.runtimeType,
        listener: _coordonnerLecture,
        child: BlocConsumer<ChatCubit, ChatState>(
          listener: (context, state) {
            if (state is ChatLoaded) _scrollToBottom();
          },
          builder: (context, state) {
            if (state is ChatLoading || state is ChatInitial) {
              return const Center(child: CircularProgressIndicator());
            }

            if (state is ChatError) {
              return Center(child: Text(state.message));
            }

            if (state is ChatLoaded) {
              return Column(
                children: [
                  // Liste des messages
                  Expanded(
                    child: state.messages.isEmpty
                        ? const Center(
                            child: Text('Commencez la conversation',
                                style: TextStyle(color: KColors.textHint)))
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            itemCount: state.messages.length,
                            itemBuilder: (_, i) => MessageBubble(
                              message: state.messages[i],
                              isMine: state.messages[i].isFrom(widget.currentUserId),
                            ),
                          ),
                  ),
                  // Zone de saisie (texte ou message vocal)
                  ZoneSaisieChat(
                    controleur: _controller,
                    envoiTexteEnCours: state.sending,
                    onEnvoyerTexte: _send,
                    onEnvoyerVocal: _envoyerVocal,
                  ),
                ],
              );
            }

            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }
}
