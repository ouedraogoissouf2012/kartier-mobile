import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/entities/piece_identite.dart';
import '../libelles_kyc.dart';

/// La pièce telle qu'elle partira, pour que le prestataire vérifie qu'elle est entière et lisible.
///
/// L'image décodée n'est gardée dans le cache d'images de Flutter que le temps de l'aperçu : elle en
/// est retirée dès que la pièce change ou que l'aperçu disparaît (envoi, retrait, page fermée).
class ApercuPieceIdentite extends StatefulWidget {
  const ApercuPieceIdentite({super.key, required this.piece});

  final PieceIdentite piece;

  /// Largeur de décodage : assez pour un écran large, sans garder l'image pleine taille en mémoire.
  static const largeurDecodage = 1080;

  /// Fournisseur d'image d'une pièce : les tests le reconstruisent pour interroger le cache.
  @visibleForTesting
  static ImageProvider fournisseur(PieceIdentite piece) =>
      ResizeImage(MemoryImage(piece.octets), width: largeurDecodage, allowUpscaling: false);

  @override
  State<ApercuPieceIdentite> createState() => _ApercuPieceIdentiteState();
}

class _ApercuPieceIdentiteState extends State<ApercuPieceIdentite> {
  late ImageProvider _image = ApercuPieceIdentite.fournisseur(widget.piece);

  @override
  void didUpdateWidget(ApercuPieceIdentite ancien) {
    super.didUpdateWidget(ancien);
    if (!identical(ancien.piece, widget.piece)) {
      _oublier(_image);
      _image = ApercuPieceIdentite.fournisseur(widget.piece);
    }
  }

  @override
  void dispose() {
    _oublier(_image);
    super.dispose();
  }

  static void _oublier(ImageProvider image) => unawaited(image.evict());

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;

    return Semantics(
      container: true,
      image: true,
      label: LibellesKyc.apercu,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: couleurs.outline),
          borderRadius: BorderRadius.circular(12),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260),
            child: Image(image: _image, fit: BoxFit.contain, excludeFromSemantics: true, gaplessPlayback: true),
          ),
        ),
      ),
    );
  }
}
