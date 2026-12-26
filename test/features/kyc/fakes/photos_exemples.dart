import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

// Photos fabriquées en mémoire avec le paquet `image`, comme un téléphone les écrirait : contenu,
// orientation EXIF et métadonnées de prise de vue (position GPS, modèle d'appareil, date).

final rouge = img.ColorRgb8(220, 20, 20);
final blanc = img.ColorRgb8(255, 255, 255);

/// Image blanche de [largeur] × [hauteur], carré rouge de 10 pixels en haut à gauche.
img.Image imageAvecRepere(int largeur, int hauteur) {
  final image = img.Image(width: largeur, height: hauteur);
  img.fill(image, color: blanc);
  img.fillRect(image, x1: 0, y1: 0, x2: 9, y2: 9, color: rouge);
  return image;
}

/// Métadonnées qu'un téléphone écrit dans une photo : rien de cela ne doit partir au serveur.
void ajouterMetadonneesDePriseDeVue(img.Image image) {
  image.exif.gpsIfd['GPSLatitudeRef'] = img.IfdValueAscii('N');
  image.exif.gpsIfd['GPSLatitude'] = img.IfdValueRational(5, 1);
  image.exif.gpsIfd['GPSLongitudeRef'] = img.IfdValueAscii('W');
  image.exif.gpsIfd['GPSLongitude'] = img.IfdValueRational(4, 1);
  image.exif.imageIfd['Make'] = img.IfdValueAscii('Tecno');
  image.exif.imageIfd['Model'] = img.IfdValueAscii('Spark 20');
  image.exif.imageIfd['DateTime'] = img.IfdValueAscii('2026:12:24 10:15:30');
}

/// JPEG de [largeur] × [hauteur] (pixels tels qu'enregistrés), avec position GPS et, si
/// [orientation] est donné, l'orientation EXIF à appliquer pour l'afficher.
Uint8List jpegDeTelephone(int largeur, int hauteur, {int? orientation, int qualite = 92}) {
  final image = imageAvecRepere(largeur, hauteur);
  ajouterMetadonneesDePriseDeVue(image);
  if (orientation != null) image.exif.imageIfd.orientation = orientation;
  return img.encodeJpg(image, quality: qualite);
}

/// Capture d'écran PNG à fond transparent, carré rouge opaque en haut à gauche.
Uint8List pngTransparent(int largeur, int hauteur) {
  final image = img.Image(width: largeur, height: hauteur, numChannels: 4);
  img.fill(image, color: img.ColorRgba8(0, 0, 0, 0));
  img.fillRect(image, x1: 0, y1: 0, x2: 9, y2: 9, color: img.ColorRgba8(220, 20, 20, 255));
  return img.encodePng(image);
}

/// Bruit pseudo-aléatoire (générateur congruentiel, reproductible) : se compresse mal, ce qui
/// éprouve la limite de taille.
Uint8List jpegBruite(int largeur, int hauteur) {
  final image = img.Image(width: largeur, height: hauteur);
  var graine = 12345;
  int suivant() => (graine = (graine * 1103515245 + 12345) & 0x7fffffff) & 0xff;
  for (final pixel in image) {
    pixel
      ..r = suivant()
      ..g = suivant()
      ..b = suivant();
  }
  return img.encodeJpg(image, quality: 100);
}

/// WebP sans perte d'un pixel (exemple de référence de détection du format), que le paquet `image`
/// sait lire mais pas écrire.
final Uint8List webpUnPixel = base64.decode('UklGRhoAAABXRUJQVlA4TA0AAAAvAAAAEAcQERGIiP4HAA==');

/// JPEG valide de 64 × 48 dont l'en-tête (segment SOF0) annonce [largeur] × [hauteur] : ce que
/// verrait l'application d'une photo en très haute définition, sans en payer le décodage.
Uint8List jpegAnnoncant(int largeur, int hauteur) {
  final jpeg = Uint8List.fromList(img.encodeJpg(imageAvecRepere(64, 48)));
  for (var i = 0; i + 8 < jpeg.length; i++) {
    if (jpeg[i] == 0xFF && jpeg[i + 1] == 0xC0) {
      // FF C0, longueur (2), précision (1), hauteur (2), largeur (2).
      jpeg[i + 5] = hauteur >> 8;
      jpeg[i + 6] = hauteur & 0xFF;
      jpeg[i + 7] = largeur >> 8;
      jpeg[i + 8] = largeur & 0xFF;
      return jpeg;
    }
  }
  throw StateError('segment SOF0 introuvable');
}

/// En-tête d'une photo HEIC (iPhone, certains Android) : boîte `ftyp` de marque `heic`.
final Uint8List debutHeic = Uint8List.fromList([
  0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70, 0x68, 0x65, 0x69, 0x63, //
  0x00, 0x00, 0x00, 0x00, 0x6D, 0x69, 0x66, 0x31, 0x68, 0x65, 0x69, 0x63,
  for (var i = 0; i < 64; i++) i,
]);

/// Vrai si [jpeg] contient un segment APP1 (EXIF ou XMP) : `FF E1` ne peut apparaître ailleurs
/// dans un JPEG (un `FF` des données compressées est toujours suivi de `00` ou d'un marqueur RST).
bool contientSegmentApp1(Uint8List jpeg) {
  for (var i = 0; i + 1 < jpeg.length; i++) {
    if (jpeg[i] == 0xFF && jpeg[i + 1] == 0xE1) return true;
  }
  return false;
}
