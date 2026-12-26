import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/error/failures.dart';
import 'package:kartier_mobile/features/kyc/data/datasources/kyc_remote_datasource.dart';
import 'package:kartier_mobile/features/kyc/data/repositories/kyc_repository_impl.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/dossier_kyc.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/format_piece_identite.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/piece_identite.dart';
import 'package:kartier_mobile/features/kyc/domain/entities/statut_kyc.dart';

import '../../../helpers/fake_http_client_adapter.dart';
import '../../../helpers/formulaire_multipart.dart';
import '../fakes/reponses_backend_kyc.dart';

// Pile réelle (Dio configuré comme celui d'ApiClient, datasource, modèle, repository) : seul le
// réseau est simulé. Le corps multipart est relu octet par octet tel qu'il serait parti.

const _statut = '/prestataires/kyc';
const _envoi = '/prestataires/kyc/submit';

/// Contenu binaire qui éprouve l'encodage : signature JPEG, puis les 256 valeurs d'octet (dont
/// `\r\n` et `-`, qui pourraient être pris pour une frontière), deux fois.
final Uint8List _octetsPiece = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, for (var i = 0; i < 512; i++) i % 256]);

PieceIdentite _piece([Uint8List? octets]) =>
    PieceIdentite(octets: octets ?? _octetsPiece, format: FormatPieceIdentite.jpeg, largeur: 2000, hauteur: 1500);

void main() {
  late FakeHttpClientAdapter adaptateur;
  late KycRepositoryImpl depot;

  setUp(() {
    adaptateur = FakeHttpClientAdapter();
    // Comme ApiClient : un Content-Type JSON par défaut, que l'envoi multipart doit remplacer.
    final dio = dioDeTest(adaptateur)..options.headers['Content-Type'] = 'application/json';
    depot = KycRepositoryImpl(KycRemoteDatasource(dio));
  });

  final soumisLe = DateTime.utc(2026, 12, 24, 10, 15, 30);

  group('GET /prestataires/kyc', () {
    test('rien soumis : dossier non soumis, la requête ne désigne aucun compte', () async {
      adaptateur.repondre('GET', _statut, corps: dossierNonSoumisBackend());

      expect(await depot.consulter(), const DossierKyc.nonSoumis());
      final requete = adaptateur.requetes.single;
      expect(requete.method, 'GET');
      expect(requete.path, _statut);
      expect(requete.queryParameters, isEmpty);
    });

    test('refusé : motif et dates', () async {
      adaptateur.repondre('GET', _statut, corps: dossierRefuseBackend(motif: 'Photo floue'));

      final dossier = await depot.consulter();

      expect(dossier.statut, StatutKyc.refusee);
      expect(dossier.motifRefus, 'Photo floue');
      expect(dossier.permetSoumission, isTrue);
    });

    test('réponse incohérente : ServerFailure, jamais un dossier inventé', () async {
      adaptateur.repondre('GET', _statut, corps: dossierBackend(statut: 'PENDING'));

      await expectLater(depot.consulter(), throwsA(isA<ServerFailure>()));
    });

    for (final (cas, statut, attendu) in <(String, int, Matcher)>[
      ('compte qui n’est pas prestataire (403)', 403, equals(const ForbiddenFailure())),
      ('session expirée (401)', 401, isA<UnauthorizedFailure>()),
      ('erreur du serveur (500)', 500, isA<ServerFailure>()),
    ]) {
      test('$cas : Failure typée', () async {
        adaptateur.repondre('GET', _statut, statut: statut, corps: erreurBackend(statut, 'refus'));

        await expectLater(depot.consulter(), throwsA(attendu));
      });
    }

    test('hors ligne : NetworkFailure', () async {
      adaptateur.couperReseau('GET', _statut);

      await expectLater(depot.consulter(), throwsA(isA<NetworkFailure>()));
    });
  });

  group('POST /prestataires/kyc/submit', () {
    test('formulaire multipart : une seule partie « document », le JPEG exact, rien d’autre', () async {
      adaptateur.repondre('POST', _envoi, corps: dossierEnAttenteBackend());

      final dossier = await depot.soumettre(_piece());

      expect(
        dossier,
        DossierKyc(statut: StatutKyc.enAttente, formatPiece: FormatPieceIdentite.jpeg, soumisLe: soumisLe),
      );
      final requete = adaptateur.derniere('POST', _envoi);
      expect(requete.contentType, startsWith('multipart/form-data; boundary='));
      expect(requete.queryParameters, isEmpty);
      final parties = lirePartiesMultipart(adaptateur.corpsDe(requete), requete.contentType!);
      expect(parties, hasLength(1));
      final document = parties.single;
      expect(document.entetes['content-disposition'], 'form-data; name="document"; filename="piece-identite.jpg"');
      expect(document.entetes['content-type'], 'image/jpeg');
      expect(document.contenu, _octetsPiece);
    });

    test('nom de fichier neutre : ni nom d’origine, ni identifiant', () async {
      adaptateur.repondre('POST', _envoi, corps: dossierEnAttenteBackend(typeDocument: 'PNG'));
      final png = PieceIdentite(
        octets: Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3]),
        format: FormatPieceIdentite.png,
        largeur: 10,
        hauteur: 10,
      );

      await depot.soumettre(png);

      final requete = adaptateur.derniere('POST', _envoi);
      final document = lirePartiesMultipart(adaptateur.corpsDe(requete), requete.contentType!).single;
      expect(document.entetes['content-disposition'], 'form-data; name="document"; filename="piece-identite.png"');
      expect(document.entetes['content-type'], 'image/png');
    });

    test('envoi borné dans le temps : un réseau figé ne laisse pas l’envoi en cours pour toujours', () async {
      adaptateur.repondre('POST', _envoi, corps: dossierEnAttenteBackend());

      await depot.soumettre(_piece());

      expect(adaptateur.derniere('POST', _envoi).sendTimeout, const Duration(minutes: 2));
      expect(KycRemoteDatasource.delaiEnvoi, const Duration(minutes: 2));
    });

    test('progression : parts croissantes de 0 à 1, la dernière à 1', () async {
      adaptateur.repondre('POST', _envoi, corps: dossierEnAttenteBackend());
      final parts = <double>[];

      await depot.soumettre(_piece(Uint8List(200 * 1024)..[0] = 0xFF), progression: parts.add);

      expect(parts, isNotEmpty);
      expect(parts.last, 1.0);
      expect(parts, everyElement(inInclusiveRange(0.0, 1.0)));
      for (var i = 1; i < parts.length; i++) {
        expect(parts[i], greaterThanOrEqualTo(parts[i - 1]));
      }
    });

    test('nouvelle tentative : un formulaire neuf, complet, à chaque envoi', () async {
      adaptateur.couperReseau('POST', _envoi);
      await expectLater(depot.soumettre(_piece()), throwsA(isA<NetworkFailure>()));
      adaptateur.repondre('POST', _envoi, corps: dossierEnAttenteBackend());

      await depot.soumettre(_piece());

      expect(adaptateur.requetes, hasLength(2));
      for (final requete in adaptateur.requetes) {
        expect(lirePartiesMultipart(adaptateur.corpsDe(requete), requete.contentType!).single.contenu, _octetsPiece);
      }
    });

    group('refus motivés du serveur : Failure typée avec son motif', () {
      for (final (cas, statut, message, attendu) in <(String, int, String, Failure)>[
        (
          'format refusé (400)',
          400,
          'Format non accepté : la pièce d’identité doit être une image JPEG ou PNG, ou un PDF',
          const ValidationFailure('Format non accepté : la pièce d’identité doit être une image JPEG ou PNG, ou un PDF'),
        ),
        (
          'examen en cours (409)',
          409,
          'Votre pièce d’identité est en cours d’examen : attendez la décision avant d’en soumettre une autre',
          const ConflictFailure(
            'Votre pièce d’identité est en cours d’examen : attendez la décision avant d’en soumettre une autre',
          ),
        ),
        (
          'trop volumineuse (413)',
          413,
          'Le document dépasse la taille maximale de 5 Mo',
          const PayloadTooLargeFailure('Le document dépasse la taille maximale de 5 Mo'),
        ),
        (
          'pas un formulaire multipart (415)',
          415,
          'Type de contenu non pris en charge : attendu multipart/form-data',
          const UnsupportedMediaTypeFailure('Type de contenu non pris en charge : attendu multipart/form-data'),
        ),
      ]) {
        test(cas, () async {
          adaptateur.repondre('POST', _envoi, statut: statut, corps: erreurBackend(statut, message));

          await expectLater(depot.soumettre(_piece()), throwsA(attendu));
        });
      }
    });

    test('compte client ou désactivé (403) : ForbiddenFailure', () async {
      adaptateur.repondre('POST', _envoi, statut: 403, corps: erreurBackend(403, 'Compte désactivé'));

      await expectLater(depot.soumettre(_piece()), throwsA(const ForbiddenFailure()));
    });

    test('hors ligne : NetworkFailure', () async {
      adaptateur.couperReseau('POST', _envoi);

      await expectLater(depot.soumettre(_piece()), throwsA(isA<NetworkFailure>()));
    });

    test('réponse 200 qui n’est pas un dossier en attente : ServerFailure, rien n’est tenu pour envoyé', () async {
      adaptateur.repondre('POST', _envoi, corps: dossierRefuseBackend());

      await expectLater(depot.soumettre(_piece()), throwsA(isA<ServerFailure>()));
    });

    test('réponse illisible : ServerFailure', () async {
      adaptateur.repondre('POST', _envoi, corps: 'ok');

      await expectLater(depot.soumettre(_piece()), throwsA(isA<ServerFailure>()));
    });
  });

  test('le contenu de la pièce ne figure dans aucun message d’échec', () async {
    adaptateur.repondre('POST', _envoi, corps: dossierBackend(statut: 'PENDING'));
    final secret = Uint8List.fromList(utf8.encode('ÿØÿNOM=KOUASSI;NE_LE=01/01/1990'));

    final echec = await depot.soumettre(_piece(secret)).then<Object?>((_) => null, onError: (Object e) => e);

    expect(echec, isA<ServerFailure>());
    expect(echec.toString(), isNot(contains('KOUASSI')));
    expect(_piece(secret).toString(), isNot(contains('KOUASSI')));
  });

  test('seul l’envoi de la pièce est borné dans le temps : la lecture du statut garde les délais du client', () async {
    adaptateur.repondre('GET', _statut, corps: dossierNonSoumisBackend());

    await depot.consulter();

    expect(adaptateur.requetes.single.sendTimeout, isNull);
  });
}
