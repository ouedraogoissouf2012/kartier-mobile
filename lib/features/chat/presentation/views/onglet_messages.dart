import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/hors_ligne/bandeau_hors_ligne.dart';
import '../../../../core/hors_ligne/lecture.dart';
import '../viewmodels/conversations_cubit.dart';
import 'conversations_page.dart';

/// Onglet « Messages » de l'accueil : mes conversations, avec l'indicateur hors ligne quand la liste
/// vient de sa copie locale (#15). Attend un [ConversationsCubit] fourni par l'accueil. Extrait tel
/// quel de `home_page.dart` (#15) pour être testé.
class OngletMessages extends StatelessWidget {
  final String currentUserId;

  const OngletMessages({super.key, required this.currentUserId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F4F0),
      appBar: AppBar(
        title: Text(
          'Messages',
          style: GoogleFonts.spaceGrotesk(
            fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.3,
          ),
        ),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1A0A00),
        elevation: 0,
        scrolledUnderElevation: 1,
        shadowColor: const Color(0x12000000),
      ),
      body: BlocBuilder<ConversationsCubit, ConversationsState>(
        builder: (context, state) {
          if (state is ConversationsLoading || state is ConversationsInitial) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFFE07B39)),
            );
          }
          if (state is ConversationsError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline_rounded, size: 48, color: Colors.grey),
                  const SizedBox(height: 16),
                  Text(state.message, style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => context.read<ConversationsCubit>().load(),
                    child: const Text('Réessayer'),
                  ),
                ],
              ),
            );
          }
          if (state is ConversationsLoaded) {
            final provenance = state.provenance;
            return Column(
              children: [
                // Hors ligne (#15) : la liste vient de sa copie locale ; l'indicateur dit de quand.
                if (provenance is DuCache)
                  BandeauHorsLigne(
                    copie: provenance,
                    onActualiser: () => context.read<ConversationsCubit>().load(),
                  ),
                Expanded(
                  child: RefreshIndicator(
                    color: const Color(0xFFE07B39),
                    onRefresh: () => context.read<ConversationsCubit>().load(),
                    child: ConversationsPage(
                      conversations: state.conversations,
                      currentUserId: currentUserId,
                      onTap: (conv) {
                        final interlocuteur = conv.interlocuteurNom(currentUserId);
                        context.push(
                          '/chat/${conv.id}?nom=${Uri.encodeComponent(interlocuteur)}',
                        );
                      },
                    ),
                  ),
                ),
              ],
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }
}
