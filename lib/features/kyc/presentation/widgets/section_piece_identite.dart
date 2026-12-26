import 'package:flutter/material.dart';

import '../../domain/entities/echec_photo.dart';
import '../../domain/entities/source_photo.dart';
import '../libelles_kyc.dart';
import '../viewmodels/verification_identite_cubit.dart';
import 'apercu_piece_identite.dart';
import 'bandeau_kyc.dart';

/// Envoi de la pièce d'identité, selon son [etape] : choix de la photo, préparation, aperçu avant
/// envoi, envoi en cours. Les boutons occupent toute la largeur, l'un sous l'autre : aucun libellé
/// tronqué, même en texte agrandi.
class SectionPieceIdentite extends StatelessWidget {
  const SectionPieceIdentite({
    super.key,
    required this.etape,
    required this.onChoisir,
    required this.onEnvoyer,
    required this.onRetirer,
    required this.onOuvrirReglages,
  });

  final EtapePiece etape;
  final ValueChanged<SourcePhoto> onChoisir;
  final VoidCallback onEnvoyer;
  final VoidCallback onRetirer;
  final VoidCallback onOuvrirReglages;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final texteSecondaire = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(LibellesKyc.titreSection, style: theme.textTheme.titleLarge)),
        const SizedBox(height: 8),
        Text(LibellesKyc.conseils, style: texteSecondaire),
        const SizedBox(height: 16),
        ...switch (etape) {
          AucunePiece(:final echec) => [
              if (echec != null) ...[_bandeauPhoto(echec), const SizedBox(height: 16)],
              FilledButton.icon(
                onPressed: () => onChoisir(SourcePhoto.camera),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text(LibellesKyc.prendrePhoto),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => onChoisir(SourcePhoto.galerie),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text(LibellesKyc.choisirGalerie),
              ),
            ],
          PreparationPiece() => [const _Preparation()],
          PiecePrete(:final piece, :final echec) => [
              ApercuPieceIdentite(piece: piece),
              const SizedBox(height: 16),
              if (echec != null) ...[
                BandeauKyc(message: LibellesKyc.echecEnvoi(echec), ton: TonKyc.danger),
                const SizedBox(height: 16),
              ],
              if (echec == null || echec.cause.peutReessayer) ...[
                FilledButton.icon(
                  onPressed: onEnvoyer,
                  icon: const Icon(Icons.send_rounded),
                  label: Text(echec == null ? LibellesKyc.envoyer : LibellesKyc.reessayerEnvoi),
                ),
                const SizedBox(height: 8),
              ],
              OutlinedButton.icon(
                onPressed: () => onChoisir(SourcePhoto.camera),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text(LibellesKyc.reprendrePhoto),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => onChoisir(SourcePhoto.galerie),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text(LibellesKyc.choisirAutre),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: theme.colorScheme.onSurface),
                onPressed: onRetirer,
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text(LibellesKyc.retirerPhoto),
              ),
            ],
          EnvoiPiece(:final piece, :final part) => [
              ApercuPieceIdentite(piece: piece),
              const SizedBox(height: 16),
              _Envoi(part: part),
            ],
        },
        const SizedBox(height: 16),
        Text(LibellesKyc.confidentialite, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface)),
      ],
    );
  }

  /// L'accès refusé à l'appareil photo se rend dans les réglages : le bandeau y mène.
  Widget _bandeauPhoto(EchecPhoto echec) => BandeauKyc(
        message: LibellesKyc.echecPhoto(echec),
        ton: switch (echec) {
          AccesCameraRefuse() || AucuneCamera() => TonKyc.attention,
          _ => TonKyc.danger,
        },
        action: echec is AccesCameraRefuse ? (libelle: LibellesKyc.ouvrirReglages, onPressed: onOuvrirReglages) : null,
      );
}

class _Preparation extends StatelessWidget {
  const _Preparation();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      container: true,
      liveRegion: true,
      child: Row(
        children: [
          const ExcludeSemantics(
            child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              LibellesKyc.preparation,
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}

class _Envoi extends StatelessWidget {
  const _Envoi({required this.part});

  final double? part;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final texte = LibellesKyc.progression(part);

    return Semantics(
      container: true,
      liveRegion: true,
      label: texte,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(value: part),
          const SizedBox(height: 8),
          Text(texte, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface)),
        ],
      ),
    );
  }
}
