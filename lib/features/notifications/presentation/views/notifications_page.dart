import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/cause_echec_chargement.dart';
import '../viewmodels/notifications_cubit.dart';
import '../widgets/etat_echec_notifications.dart';
import '../widgets/etat_vide_notifications.dart';
import '../widgets/liste_notifications.dart';

/// Boîte de réception : notifications groupées par jour, compteur des non lues et « Tout marquer
/// comme lu », « tirer pour actualiser ».
///
/// Attend un [NotificationsCubit] fourni par l'appelant (la route `/notifications`).
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, this.horloge = DateTime.now});

  /// Date et heure de l'appareil, qui fixent les rubriques (« Aujourd’hui », « Hier »…).
  final DateTime Function() horloge;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  @override
  void initState() {
    super.initState();
    context.read<NotificationsCubit>().charger();
  }

  Future<void> _actualiser() async {
    final resultat = await context.read<NotificationsCubit>().actualiser();
    if (!mounted) return;
    switch (resultat) {
      case ActionEchouee(cause: CauseEchecChargement.horsLigne):
        _annoncer('Pas de connexion internet : la liste n’a pas pu être actualisée.');
      case ActionEchouee():
        _annoncer('La liste n’a pas pu être actualisée. Réessayez dans un instant.');
      case ActionReussie() || ActionIgnoree():
        break;
    }
  }

  Future<void> _toutMarquerLu() async {
    final resultat = await context.read<NotificationsCubit>().toutMarquerLu();
    if (!mounted) return;
    switch (resultat) {
      case ActionReussie():
        _annoncer('Toutes les notifications sont marquées comme lues.');
      case ActionEchouee(cause: CauseEchecChargement.horsLigne):
        _annoncer('Pas de connexion internet : vos notifications n’ont pas été marquées comme lues.');
      case ActionEchouee():
        _annoncer('Vos notifications n’ont pas pu être marquées comme lues. Réessayez dans un instant.');
      case ActionIgnoree():
        break;
    }
  }

  /// Message bref, lu aussi par les lecteurs d'écran.
  void _annoncer(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: BlocBuilder<NotificationsCubit, NotificationsState>(
        builder: (context, etat) => switch (etat) {
          final NotificationsChargees chargees => RefreshIndicator(
              onRefresh: _actualiser,
              child: chargees.notifications.isEmpty
                  ? const EtatVideNotifications()
                  : ListeNotifications(
                      etat: chargees,
                      maintenant: widget.horloge(),
                      onToutMarquerLu: _toutMarquerLu,
                    ),
            ),
          NotificationsEchec(:final cause) => EtatEchecNotifications(
              cause: cause,
              onReessayer: context.read<NotificationsCubit>().charger,
            ),
          NotificationsInitial() || NotificationsChargement() => const Center(
              child: CircularProgressIndicator(semanticsLabel: 'Chargement des notifications'),
            ),
        },
      ),
    );
  }
}
