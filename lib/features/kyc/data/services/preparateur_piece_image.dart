import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../../domain/entities/echec_photo.dart';
import '../../domain/entities/format_piece_identite.dart';
import '../../domain/entities/piece_identite.dart';
import '../../domain/entities/regles_piece_identite.dart';
import '../../domain/services/preparateur_piece.dart';

/// Préparation d'une photo de pièce d'identité en pur Dart (paquet `image`), dans un isolat à part :
/// décoder une photo de 12 Mpx prend environ une seconde, l'interface reste fluide pendant ce temps.
///
/// Rien n'est écrit sur le disque : la photo entre en mémoire, la pièce en sort en mémoire.
class PreparateurPieceImage implements PreparateurPiece {
  const PreparateurPieceImage({this.regles = ReglesPieceIdentite.standard});

  final ReglesPieceIdentite regles;

  @override
  Future<PieceIdentite> preparer(Uint8List photoBrute) {
    final regles = this.regles;
    return Isolate.run(() => preparerPieceIdentite(photoBrute, regles));
  }
}

/// Décode [photoBrute], la normalise ([normaliserPhoto]) et l'encode en JPEG à la première qualité
/// de [ReglesPieceIdentite.qualitesJpeg] qui tient dans [ReglesPieceIdentite.tailleMaxOctets].
///
/// Lève [PhotoIllisible] (format non lu, contenu abîmé), [PhotoTropGrande] (décidé sur l'en-tête,
/// avant tout décodage) ou [PieceTropVolumineuse].
PieceIdentite preparerPieceIdentite(Uint8List photoBrute, ReglesPieceIdentite regles) =>
    _encoder(normaliserPhoto(_decoder(photoBrute, regles), regles), regles);

/// L'image telle qu'elle partira : sans aucune métadonnée (position GPS, appareil, date de prise de
/// vue…), réduite à [ReglesPieceIdentite.dimensionsReduites], redressée selon son orientation EXIF,
/// opaque sur fond blanc (une zone transparente deviendrait noire en JPEG), 8 bits par canal.
///
/// La réduction précède le redressement : tourner l'image réduite coûte bien moins de mémoire, et le
/// côté le plus long, seul borné, ne change pas en tournant.
img.Image normaliserPhoto(img.Image decodee, ReglesPieceIdentite regles) {
  final orientation = decodee.exif.imageIfd.orientation;
  // Toutes les métadonnées tombent ici ; et sans orientation, copyResize ne redresse pas l'image en
  // pleine taille avant de la réduire.
  decodee.exif = img.ExifData();
  final (largeur, hauteur) = regles.dimensionsReduites(decodee.width, decodee.height);
  var image = largeur == decodee.width && hauteur == decodee.height
      ? decodee
      : img.copyResize(decodee, width: largeur, height: hauteur, interpolation: img.Interpolation.average);
  if (orientation != null && orientation != 1) {
    image.exif.imageIfd.orientation = orientation;
    image = img.bakeOrientation(image);
  }
  final opaque = img.Image(width: image.width, height: image.height);
  img.fill(opaque, color: img.ColorRgb8(255, 255, 255));
  return img.compositeImage(opaque, image);
}

/// Formats lus : ceux que rendent l'appareil photo et le sélecteur de photos d'Android. Liste fermée,
/// essayée dans l'ordre : un décodeur permissif (TGA…) prendrait des octets quelconques pour une
/// image et en tirerait du bruit. Le HEIC n'est pas lu (aucun décodeur en pur Dart).
List<img.Decoder> _decodeurs() => [img.JpegDecoder(), img.PngDecoder(), img.WebPDecoder()];

img.Image _decoder(Uint8List octets, ReglesPieceIdentite regles) {
  final decodeur = _decodeurPour(octets);
  if (decodeur == null) throw const PhotoIllisible();
  // Les octets viennent de l'appareil, pas de l'application : toute erreur de lecture (RangeError
  // d'un fichier tronqué…) signifie une photo illisible, jamais un plantage.
  final img.DecodeInfo? entete;
  try {
    entete = decodeur.startDecode(octets);
  } catch (_) {
    throw const PhotoIllisible();
  }
  if (entete == null || entete.width <= 0 || entete.height <= 0) throw const PhotoIllisible();
  if (entete.width * entete.height > regles.pixelsSourceMax) {
    throw PhotoTropGrande(largeur: entete.width, hauteur: entete.height);
  }
  final img.Image? image;
  try {
    image = decodeur.decode(octets, frame: 0);
  } catch (_) {
    throw const PhotoIllisible();
  }
  if (image == null) throw const PhotoIllisible();
  return image;
}

img.Decoder? _decodeurPour(Uint8List octets) {
  for (final decodeur in _decodeurs()) {
    try {
      if (decodeur.isValidFile(octets)) return decodeur;
    } catch (_) {
      // Contenu trop court pour ce format (PngDecoder lève alors une RangeError) : format suivant.
    }
  }
  return null;
}

PieceIdentite _encoder(img.Image image, ReglesPieceIdentite regles) {
  if (regles.qualitesJpeg.isEmpty) throw ArgumentError('aucune qualité JPEG à essayer');
  var plusCompacte = 0;
  for (final qualite in regles.qualitesJpeg) {
    final jpeg = img.encodeJpg(image, quality: qualite, chroma: img.JpegChroma.yuv420);
    if (jpeg.length <= regles.tailleMaxOctets) {
      return PieceIdentite(octets: jpeg, format: FormatPieceIdentite.jpeg, largeur: image.width, hauteur: image.height);
    }
    plusCompacte = jpeg.length;
  }
  throw PieceTropVolumineuse(plusCompacte);
}
