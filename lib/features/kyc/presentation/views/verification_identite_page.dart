import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../libelles_kyc.dart';
import '../viewmodels/verification_identite_cubit.dart';
import '../widgets/carte_statut_kyc.dart';
import '../widgets/etat_echec_kyc.dart';
import '../widgets/section_piece_identite.dart';

/// Vérification d'identité du prestataire (#12) : le statut de son dossier et, quand le serveur
/// l'accepte (rien envoyé, ou pièce refusée), l'envoi d'une photo de sa carte d'identité.
///
/// Attend un [VerificationIdentiteCubit] fourni par l'appelant (routeur).
class VerificationIdentitePage extends StatefulWidget {
  const VerificationIdentitePage({super.key, this.versHeureLocale = heureLocaleDeLAppareil});

  /// Conversion vers l'heure de l'appareil, remplacée par les tests d'un autre fuseau.
  final DateTime Function(DateTime instant) versHeureLocale;

  @override
  State<VerificationIdentitePage> createState() => _VerificationIdentitePageState();
}

class _VerificationIdentitePageState extends State<VerificationIdentitePage> {
  @override
  void initState() {
    super.initState();
    context.read<VerificationIdentiteCubit>().charger();
  }

  Future<void> _envoyer() async {
    final cubit = context.read<VerificationIdentiteCubit>();
    final messager = ScaffoldMessenger.of(context);
    final annonce = LibellesKyc.annonce(await cubit.envoyer());
    if (annonce == null || !mounted) return;
    messager.showSnackBar(SnackBar(content: Text(annonce.$1)));
  }

  Future<void> _ouvrirReglages() async {
    final cubit = context.read<VerificationIdentiteCubit>();
    final messager = ScaffoldMessenger.of(context);
    if (await cubit.ouvrirReglages() || !mounted) return;
    messager.showSnackBar(const SnackBar(content: Text(LibellesKyc.reglagesIndisponibles)));
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<VerificationIdentiteCubit>();

    return Scaffold(
      appBar: AppBar(title: const Text(LibellesKyc.titrePage)),
      body: SafeArea(
        child: BlocBuilder<VerificationIdentiteCubit, EtatVerificationIdentite>(
          builder: (context, etat) => switch (etat) {
            VerificationInitiale() || VerificationChargement() => const Center(
                child: CircularProgressIndicator(semanticsLabel: LibellesKyc.chargement),
              ),
            VerificationEchec(:final cause) => Center(
                child: SingleChildScrollView(child: EtatEchecKyc(cause: cause, onReessayer: cubit.charger)),
              ),
            VerificationAffichee(:final dossier, :final etape) => ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  CarteStatutKyc(dossier: dossier, versHeureLocale: widget.versHeureLocale),
                  if (dossier.permetSoumission) ...[
                    const SizedBox(height: 24),
                    SectionPieceIdentite(
                      etape: etape,
                      onChoisir: cubit.choisirPhoto,
                      onEnvoyer: _envoyer,
                      onRetirer: cubit.retirerPhoto,
                      onOuvrirReglages: _ouvrirReglages,
                    ),
                  ],
                ],
              ),
          },
        ),
      ),
    );
  }
}
