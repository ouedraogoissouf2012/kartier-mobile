import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/statut_kyc.dart';
import '../libelles_kyc.dart';
import '../viewmodels/apercu_kyc_cubit.dart';
import 'couleurs_kyc.dart';

/// Statut de la vérification d'identité sur le profil du prestataire, et accès à la page où il
/// envoie sa pièce. Attend un [ApercuKycCubit] ; le statut est relu au retour de la page.
class TuileVerificationIdentite extends StatelessWidget {
  const TuileVerificationIdentite({super.key});

  Future<void> _ouvrir(BuildContext context) async {
    final apercu = context.read<ApercuKycCubit>();
    await context.push(AppConstants.verificationIdentiteRoute);
    if (!apercu.isClosed) await apercu.charger();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<ApercuKycCubit, EtatApercuKyc>(
      builder: (context, etat) {
        final (icone, couleur) = switch (etat) {
          ApercuKycCharge(:final statut) => (
              switch (statut) {
                StatutKyc.nonSoumis => Icons.badge_outlined,
                StatutKyc.enAttente => Icons.hourglass_top_rounded,
                StatutKyc.validee => Icons.verified_user_rounded,
                StatutKyc.refusee => Icons.error_outline_rounded,
              },
              couleursDuTon(theme, LibellesKyc.tonStatut(statut)),
            ),
          _ => (Icons.badge_outlined, (theme.colorScheme.surfaceContainerHighest, theme.colorScheme.onSurface)),
        };
        final (fondIcone, contenuIcone) = couleur;

        return Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: ExcludeSemantics(
              child: CircleAvatar(backgroundColor: fondIcone, child: Icon(icone, color: contenuIcone)),
            ),
            title: Text(LibellesKyc.titrePage, style: theme.textTheme.titleMedium),
            subtitle: Text(
              LibellesKyc.resume(etat),
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface),
            ),
            trailing: ExcludeSemantics(child: Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurface)),
            onTap: () => _ouvrir(context),
          ),
        );
      },
    );
  }
}
