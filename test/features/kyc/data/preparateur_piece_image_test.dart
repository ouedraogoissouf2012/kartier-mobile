import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kartier_mobile/features/kyc/data/services/preparateur_piece_image.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/echec_photo.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/format_piece_identite.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/piece_identite.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/regles_piece_identite.dart';

import '../fakes/photos_exemples.dart';

/// Signature JPEG exigée par le serveur (`TypeDocumentKyc.JPEG` : FF D8 FF).
const _signatureJpeg = [0xFF, 0xD8, 0xFF];

/// Règles réduites pour garder des images de test petites : même logique, autres bornes.
const _petit = ReglesPieceIdentite(coteMaxPixels: 100);

img.Image _relire(PieceIdentite piece) => img.decodeJpg(piece.octets)!;

bool _estRouge(img.Pixel pixel) => pixel.r > 180 && pixel.g < 90 && pixel.b < 90;
bool _estBlanc(img.Pixel pixel) => pixel.r > 230 && pixel.g > 230 && pixel.b > 230;

void main() {
  group('photo de téléphone ordinaire', () {
    test('taille standard : 2400 × 1800 ramenée à 2000 × 1500, JPEG lisible sous 5 Mio', () {
      final piece = preparerPieceIdentite(jpegDeTelephone(2400, 1800), ReglesPieceIdentite.standard);

      expect(piece.format, FormatPieceIdentite.jpeg);
      expect(piece.octets.sublist(0, 3), _signatureJpeg);
      expect((piece.largeur, piece.hauteur), (2000, 1500));
      final relue = _relire(piece);
      expect((relue.width, relue.height), (2000, 1500));
      expect(piece.taille, lessThanOrEqualTo(ReglesPieceIdentite.standard.tailleMaxOctets));
      expect(piece.taille, piece.octets.length);
    });

    test('déjà assez petite : dimensions gardées, jamais agrandie', () {
      final piece = preparerPieceIdentite(jpegDeTelephone(80, 60), _petit);

      expect((piece.largeur, piece.hauteur), (80, 60));
      expect((_relire(piece).width, _relire(piece).height), (80, 60));
    });

    test('contenu préservé : le repère rouge reste en haut à gauche après réduction', () {
      final piece = preparerPieceIdentite(jpegDeTelephone(400, 300), _petit);

      final relue = _relire(piece);
      expect((relue.width, relue.height), (100, 75));
      expect(_estRouge(relue.getPixel(0, 0)), isTrue, reason: '${relue.getPixel(0, 0)}');
      expect(_estBlanc(relue.getPixel(99, 74)), isTrue, reason: '${relue.getPixel(99, 74)}');
    });
  });

  group('vie privée : aucune métadonnée ne part', () {
    test('position GPS, modèle et date de prise de vue retirés : aucun segment EXIF', () {
      final source = jpegDeTelephone(400, 300);
      expect(contientSegmentApp1(source), isTrue, reason: 'la photo source porte bien ses métadonnées');
      expect(img.decodeJpg(source)!.exif.gpsIfd.isEmpty, isFalse);

      final piece = preparerPieceIdentite(source, _petit);

      expect(contientSegmentApp1(piece.octets), isFalse);
      expect(_relire(piece).exif.isEmpty, isTrue);
    });

    test('même sans réduction : métadonnées retirées', () {
      final piece = preparerPieceIdentite(jpegDeTelephone(80, 60), _petit);

      expect(contientSegmentApp1(piece.octets), isFalse);
      expect(_relire(piece).exif.isEmpty, isTrue);
    });

    test('le contenu de la pièce n’apparaît pas dans sa description', () {
      final piece = preparerPieceIdentite(jpegDeTelephone(80, 60), _petit);

      expect(piece.toString(), 'PieceIdentite(jpeg, 80 × 60, ${piece.taille} octets)');
    });
  });

  group('orientation : la pièce part redressée, comme l’utilisateur l’a vue', () {
    test('orientation 6 (téléphone tenu droit) : 60 × 40 enregistrés, 40 × 60 envoyés, repère en haut à droite', () {
      final piece = preparerPieceIdentite(jpegDeTelephone(60, 40, orientation: 6), _petit);

      final relue = _relire(piece);
      expect((piece.largeur, piece.hauteur), (40, 60));
      expect((relue.width, relue.height), (40, 60));
      expect(_estRouge(relue.getPixel(39, 0)), isTrue, reason: '${relue.getPixel(39, 0)}');
      expect(_estBlanc(relue.getPixel(0, 0)), isTrue, reason: '${relue.getPixel(0, 0)}');
    });

    test('orientation 8 : repère en bas à gauche', () {
      final relue = _relire(preparerPieceIdentite(jpegDeTelephone(60, 40, orientation: 8), _petit));

      expect((relue.width, relue.height), (40, 60));
      expect(_estRouge(relue.getPixel(0, 59)), isTrue, reason: '${relue.getPixel(0, 59)}');
    });

    test('orientation 3 (tête en bas) : repère en bas à droite', () {
      final relue = _relire(preparerPieceIdentite(jpegDeTelephone(60, 40, orientation: 3), _petit));

      expect((relue.width, relue.height), (60, 40));
      expect(_estRouge(relue.getPixel(59, 39)), isTrue, reason: '${relue.getPixel(59, 39)}');
    });

    test('redressée puis réduite : 400 × 300 en orientation 6 donnent 75 × 100', () {
      final piece = preparerPieceIdentite(jpegDeTelephone(400, 300, orientation: 6), _petit);

      expect((piece.largeur, piece.hauteur), (75, 100));
      expect(_estRouge(_relire(piece).getPixel(74, 0)), isTrue);
    });

    test('image décodée qui porte encore son orientation (PNG, WebP) : redressée après réduction', () {
      // Le décodeur JPEG redresse lui-même ; pour les autres formats, normaliserPhoto s'en charge.
      final decodee = imageAvecRepere(400, 300)..exif.imageIfd.orientation = 6;
      ajouterMetadonneesDePriseDeVue(decodee);

      final normalisee = normaliserPhoto(decodee, _petit);

      expect((normalisee.width, normalisee.height), (75, 100));
      expect(_estRouge(normalisee.getPixel(74, 0)), isTrue, reason: '${normalisee.getPixel(74, 0)}');
      expect(normalisee.exif.isEmpty, isTrue);
    });

    test('orientation 1 (droite) : rien à redresser', () {
      final decodee = imageAvecRepere(60, 40)..exif.imageIfd.orientation = 1;

      final normalisee = normaliserPhoto(decodee, _petit);

      expect((normalisee.width, normalisee.height), (60, 40));
      expect(_estRouge(normalisee.getPixel(0, 0)), isTrue);
    });
  });

  group('autres formats lus', () {
    test('PNG transparent (capture d’écran) : fond blanc, jamais noir', () {
      final piece = preparerPieceIdentite(pngTransparent(80, 60), _petit);

      final relue = _relire(piece);
      expect(piece.octets.sublist(0, 3), _signatureJpeg);
      expect(_estBlanc(relue.getPixel(70, 50)), isTrue, reason: '${relue.getPixel(70, 50)}');
      expect(_estRouge(relue.getPixel(2, 2)), isTrue, reason: '${relue.getPixel(2, 2)}');
    });

    test('transparence posée sur blanc, même si l’image annonce un autre fond (bKGD d’un PNG)', () {
      final decodee = img.Image(width: 8, height: 8, numChannels: 4)
        ..backgroundColor = img.ColorRgb8(0, 0, 0);
      img.fill(decodee, color: img.ColorRgba8(0, 0, 0, 0));

      final normalisee = normaliserPhoto(decodee, _petit);

      expect(normalisee.numChannels, 3);
      expect(normalisee.hasAlpha, isFalse);
      expect(_estBlanc(normalisee.getPixel(4, 4)), isTrue, reason: '${normalisee.getPixel(4, 4)}');
      expect(_estBlanc(_relire(preparerPieceIdentite(img.encodePng(decodee), _petit)).getPixel(4, 4)), isTrue);
    });

    test('PNG à palette : converti en JPEG lisible', () {
      final palette = img.quantize(imageAvecRepere(60, 40), numberOfColors: 4);

      final relue = _relire(preparerPieceIdentite(img.encodePng(palette), _petit));

      expect((relue.width, relue.height), (60, 40));
      expect(_estRouge(relue.getPixel(2, 2)), isTrue, reason: '${relue.getPixel(2, 2)}');
    });

    test('WebP (sélecteur de photos d’Android) : converti en JPEG', () {
      final piece = preparerPieceIdentite(webpUnPixel, _petit);

      expect(piece.format, FormatPieceIdentite.jpeg);
      expect(piece.octets.sublist(0, 3), _signatureJpeg);
      expect((_relire(piece).width, _relire(piece).height), (1, 1));
    });

    test('JPEG suivi de données (photo animée Samsung) : lu', () {
      final source = Uint8List.fromList([...jpegDeTelephone(80, 60), ...List.filled(100, 0x41)]);

      expect(preparerPieceIdentite(source, _petit).largeur, 80);
    });
  });

  group('photo illisible : PhotoIllisible, rien n’est envoyé', () {
    for (final (cas, octets) in <(String, Uint8List)>[
      ('contenu vide', Uint8List(0)),
      ('octets quelconques', Uint8List.fromList(List.generate(64, (i) => (i * 37) % 256))),
      ('trois octets d’un PNG', Uint8List.fromList([0x89, 0x50, 0x4E])),
      ('photo HEIC (non lue par l’application)', debutHeic),
      ('JPEG tronqué', Uint8List.fromList(jpegDeTelephone(60, 40).sublist(0, 40))),
      ('PDF', Uint8List.fromList('%PDF-1.7\n1 0 obj\n<<>>\nendobj\n'.codeUnits)),
      ('GIF (format non retenu pour une photo)', img.encodeGif(imageAvecRepere(8, 8))),
    ]) {
      test(cas, () {
        expect(() => preparerPieceIdentite(octets, _petit), throwsA(isA<PhotoIllisible>()));
      });
    }

    test('JPEG dont l’en-tête est lisible mais les données abîmées (fin perdue)', () {
      final source = jpegDeTelephone(64, 48);
      final abime = Uint8List.fromList(source.sublist(0, source.length - 2));

      expect(() => preparerPieceIdentite(abime, _petit), throwsA(isA<PhotoIllisible>()));
    });
  });

  group('garde mémoire : photo en trop haute définition refusée avant tout décodage', () {
    test('au-delà du nombre de pixels autorisé : PhotoTropGrande, avec ses dimensions', () {
      const regles = ReglesPieceIdentite(coteMaxPixels: 100, pixelsSourceMax: 1000);

      expect(
        () => preparerPieceIdentite(jpegDeTelephone(40, 30), regles),
        throwsA(isA<PhotoTropGrande>().having((e) => (e.largeur, e.hauteur), 'dimensions', (40, 30))),
      );
    });

    test('exactement au nombre autorisé : acceptée', () {
      const regles = ReglesPieceIdentite(coteMaxPixels: 100, pixelsSourceMax: 1200);

      expect(preparerPieceIdentite(jpegDeTelephone(40, 30), regles).largeur, 40);
    });

    test('décidé sur l’en-tête seul : un JPEG qui s’annonce en 9000 × 9000 est refusé sans être décodé', () {
      // Décodé, il lèverait une erreur (données de 64 × 48) ou occuperait 243 Mo : seul l’en-tête est lu.
      expect(
        () => preparerPieceIdentite(jpegAnnoncant(9000, 9000), ReglesPieceIdentite.standard),
        throwsA(isA<PhotoTropGrande>().having((e) => (e.largeur, e.hauteur), 'dimensions', (9000, 9000))),
      );
    });

    test('valeur standard : 52 millions de pixels (capteurs de 50 Mpx)', () {
      expect(ReglesPieceIdentite.standard.pixelsSourceMax, 52000000);
    });
  });

  group('taille : la pièce tient toujours dans la limite du serveur', () {
    final source = jpegBruite(90, 90);
    final sansContrainte = preparerPieceIdentite(source, _petit);

    test('qualité 85 d’abord : à la limite exacte, c’est elle qui part', () {
      final regles = ReglesPieceIdentite(coteMaxPixels: 100, tailleMaxOctets: sansContrainte.taille);

      expect(preparerPieceIdentite(source, regles).octets, sansContrainte.octets);
    });

    test('un octet de moins : qualité suivante, plus compacte, sous la limite', () {
      final regles = ReglesPieceIdentite(coteMaxPixels: 100, tailleMaxOctets: sansContrainte.taille - 1);

      final piece = preparerPieceIdentite(source, regles);

      expect(piece.taille, lessThan(sansContrainte.taille));
      expect(_relire(piece).width, 90);
    });

    test('qualités essayées dans l’ordre donné : la première qui tient l’emporte', () {
      final q75 = preparerPieceIdentite(source, const ReglesPieceIdentite(coteMaxPixels: 100, qualitesJpeg: [75]));
      final q65 = preparerPieceIdentite(source, const ReglesPieceIdentite(coteMaxPixels: 100, qualitesJpeg: [65]));
      final regles = ReglesPieceIdentite(coteMaxPixels: 100, tailleMaxOctets: q75.taille);

      expect(preparerPieceIdentite(source, regles).octets, q75.octets);
      expect(q65.taille, lessThan(q75.taille));
    });

    test('aucune qualité ne suffit : PieceTropVolumineuse, avec la taille la plus compacte obtenue', () {
      final q65 = preparerPieceIdentite(source, const ReglesPieceIdentite(coteMaxPixels: 100, qualitesJpeg: [65]));
      const regles = ReglesPieceIdentite(coteMaxPixels: 100, tailleMaxOctets: 100);

      expect(
        () => preparerPieceIdentite(source, regles),
        throwsA(isA<PieceTropVolumineuse>().having((e) => e.octets, 'octets', q65.taille)),
      );
    });
  });

  group('PreparateurPieceImage : la préparation tourne hors du fil de l’interface', () {
    test('même résultat que la fonction appelée directement', () async {
      final source = jpegDeTelephone(400, 300, orientation: 6);

      final piece = await const PreparateurPieceImage(regles: _petit).preparer(source);

      expect(piece.octets, preparerPieceIdentite(source, _petit).octets);
      expect((piece.largeur, piece.hauteur), (75, 100));
    });

    test('un échec traverse l’isolat avec son type et ses valeurs', () async {
      const preparateur = PreparateurPieceImage(regles: ReglesPieceIdentite(pixelsSourceMax: 10));

      await expectLater(
        preparateur.preparer(jpegDeTelephone(40, 30)),
        throwsA(isA<PhotoTropGrande>().having((e) => (e.largeur, e.hauteur), 'dimensions', (40, 30))),
      );
      await expectLater(preparateur.preparer(debutHeic), throwsA(isA<PhotoIllisible>()));
    });

    test('règles standard par défaut', () {
      expect(const PreparateurPieceImage().regles, same(ReglesPieceIdentite.standard));
    });
  });
}
