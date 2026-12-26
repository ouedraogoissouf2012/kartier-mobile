import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../viewmodels/compteur_notifications_cubit.dart';

/// Cloche de l'accueil : pastille du nombre de non lues ([CompteurNotificationsCubit]) et
/// ouverture de la page des notifications. Au retour, le compteur est relu sur le serveur, qui
/// fait foi (« Tout marquer comme lu », notifications arrivées entre-temps).
class BoutonNotifications extends StatelessWidget {
  const BoutonNotifications({super.key, this.couleurIcone});

  /// Couleur de la cloche, pour une barre d'accueil qui n'est pas une `AppBar` du thème.
  final Color? couleurIcone;

  Future<void> _ouvrir(BuildContext context) async {
    final compteur = context.read<CompteurNotificationsCubit>();
    await context.push<void>(AppConstants.notificationsRoute);
    if (!compteur.isClosed) await compteur.actualiser();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CompteurNotificationsCubit, int>(
      builder: (context, nonLues) => IconButton(
        tooltip: switch (nonLues) {
          0 => 'Notifications',
          1 => 'Notifications, 1 non lue',
          _ => 'Notifications, $nonLues non lues',
        },
        onPressed: () => _ouvrir(context),
        // Le nombre est dit par l'infobulle : le chiffre de la pastille n'est pas relu.
        icon: ExcludeSemantics(
          child: Badge.count(
            count: nonLues,
            maxCount: 99,
            isLabelVisible: nonLues > 0,
            child: Icon(Icons.notifications_outlined, color: couleurIcone),
          ),
        ),
      ),
    );
  }
}
