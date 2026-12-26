import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../domain/entities/conversation.dart';
import '../../domain/repositories/chat_repository.dart';

/// Conduit l'utilisateur jusqu'à une conversation : sa page, ouverte par-dessus l'écran appelant.
/// Se termine quand l'utilisateur en revient.
typedef AfficherConversation = Future<void> Function(Conversation conversation);

sealed class OuvertureConversationState extends Equatable {
  const OuvertureConversationState();

  @override
  List<Object?> get props => [];
}

/// Aucune ouverture en cours : « Contacter » est disponible.
final class OuvertureLibre extends OuvertureConversationState {
  const OuvertureLibre();
}

/// Une ouverture est en cours, de l'appui jusqu'au retour de la conversation : demande au serveur,
/// puis conversation à l'écran. Un second appui pendant ce temps n'ouvre rien de plus.
final class OuvertureEnCours extends OuvertureConversationState {
  const OuvertureEnCours();
}

/// Pourquoi la conversation n'a pas pu être ouverte, du point de vue de l'utilisateur. Le classement
/// repose sur le type de [Failure], jamais sur le texte d'une exception.
enum CauseEchecOuverture {
  /// Serveur injoignable : vérifier la connexion, puis réessayer.
  horsLigne,

  /// 401, 403 : jeton absent, expiré ou refusé. Le backend (main 2e83d8a) ne pose aucune autre
  /// règle d'accès sur cette demande : un 403 y signifie une session à rouvrir.
  accesRefuse,

  /// 400, 409… : refus motivé du serveur. Son explication, quand elle est lisible, est montrée
  /// telle quelle ([OuvertureEchouee.motif]).
  refusMotive,

  /// 404 : le prestataire n'existe pas, ou plus.
  introuvable,

  /// Toute autre erreur (5xx, réponse illisible, anomalie) : une nouvelle tentative peut réussir.
  inconnue;

  /// Texte présenté à l'utilisateur : jamais le détail technique de l'erreur.
  String get message => switch (this) {
        CauseEchecOuverture.horsLigne => 'Pas de connexion internet. Vérifiez votre connexion, puis réessayez.',
        CauseEchecOuverture.accesRefuse => 'Accès refusé. Reconnectez-vous, puis réessayez.',
        CauseEchecOuverture.refusMotive => 'Le serveur a refusé d’ouvrir cette conversation.',
        CauseEchecOuverture.introuvable => 'Ce prestataire est introuvable.',
        CauseEchecOuverture.inconnue => 'Impossible d’ouvrir la conversation pour le moment. Réessayez.',
      };

  static CauseEchecOuverture depuis(Object erreur) => switch (erreur) {
        NetworkFailure() => horsLigne,
        UnauthorizedFailure() || ForbiddenFailure() => accesRefuse,
        RefusMotiveFailure() => refusMotive,
        NotFoundFailure() => introuvable,
        _ => inconnue,
      };
}

/// Issue d'un appui sur « Contacter », pour que l'écran l'annonce.
sealed class ResultatOuverture extends Equatable {
  const ResultatOuverture();

  @override
  List<Object?> get props => [];
}

/// La conversation a été ouverte (ou retrouvée) puis affichée ; l'utilisateur en est revenu.
final class OuvertureReussie extends ResultatOuverture {
  const OuvertureReussie(this.conversation);

  final Conversation conversation;

  @override
  List<Object?> get props => [conversation.id];
}

/// Rien n'a été fait : une ouverture était déjà en cours (double appui), ou l'écran a été fermé
/// entre-temps. Il n'y a rien à annoncer.
final class OuvertureIgnoree extends ResultatOuverture {
  const OuvertureIgnoree();
}

/// Échec à annoncer ; « Contacter » est de nouveau disponible.
final class OuvertureEchouee extends ResultatOuverture {
  const OuvertureEchouee(this.cause, {this.motif});

  final CauseEchecOuverture cause;

  /// Explication du serveur destinée à l'utilisateur (refus motivé), s'il en a donné une lisible.
  final String? motif;

  String get message => motif ?? cause.message;

  @override
  List<Object?> get props => [cause, motif];
}

/// « Contacter » un prestataire (#21) : demande au serveur LA conversation entre l'utilisateur et ce
/// prestataire (`POST /chat/conversations` : il la crée la première fois, la retrouve ensuite), puis
/// la fait afficher par [afficher].
///
/// Une seule ouverture à la fois, de l'appui jusqu'au retour de la conversation : un double appui
/// n'envoie qu'une demande et n'ouvre qu'une page. Le serveur ne protège pas deux demandes
/// simultanées du même couple (deux conversations peuvent naître) : cette garde est la seule
/// protection côté application.
class OuvertureConversationCubit extends Cubit<OuvertureConversationState> {
  OuvertureConversationCubit(this._depot, {required AfficherConversation afficher})
      : _afficher = afficher,
        super(const OuvertureLibre());

  final ChatRepository _depot;
  final AfficherConversation _afficher;

  Future<ResultatOuverture> contacter(String prestataireId) async {
    if (state is OuvertureEnCours) return const OuvertureIgnoree();
    emit(const OuvertureEnCours());

    final Conversation conversation;
    try {
      conversation = await _depot.openConversation(prestataireId: prestataireId);
    } catch (erreur, pile) {
      return _echec(erreur, pile);
    }
    // Écran fermé pendant la demande : rien à afficher.
    if (isClosed) return const OuvertureIgnoree();

    try {
      await _afficher(conversation);
    } catch (erreur, pile) {
      return _echec(erreur, pile);
    }
    if (!isClosed) emit(const OuvertureLibre());
    return OuvertureReussie(conversation);
  }

  /// Une Failure est un échec attendu (réseau, refus…). Toute autre erreur est une anomalie :
  /// signalée à l'observateur des blocs, et annoncée sans son détail technique.
  ResultatOuverture _echec(Object erreur, StackTrace pile) {
    if (erreur is! Failure) addError(erreur, pile);
    if (isClosed) return const OuvertureIgnoree();
    emit(const OuvertureLibre());
    return OuvertureEchouee(
      CauseEchecOuverture.depuis(erreur),
      motif: erreur is RefusMotiveFailure ? erreur.motif : null,
    );
  }
}
